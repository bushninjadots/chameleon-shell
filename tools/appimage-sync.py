#!/usr/bin/env python3
"""appimage-sync.py — make AppImages show up as desktop apps (launcher search, pinned apps).

Scans the usual AppImage folders for already executable images, reads each image's own .desktop and icon with 7z (the image is never run),
and writes ~/.local/share/applications/chameleon-appimage-<slug>.desktop. Images that already have a desktop
entry (same Exec path or same Name) are skipped; entries whose image is gone are removed. Unchanged images are
not re-read (size + mtime stamp in the entry). Prints a JSON summary.
"""
import configparser, hashlib, io, json, os, re, selectors, shutil, stat, subprocess, sys, tempfile, time

HOME = os.path.expanduser("~")
DATA = os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local/share")
APPS = os.path.join(DATA, "applications")
ICONS = os.path.join(DATA, "icons/chameleon-appimage")
PREFIX = "chameleon-appimage-"
SCAN = ["Applications", "AppImages", "appimages", ".local/bin", ".local/opt", "games", "Games", "opt"]
MAX_DEPTH = 3
MAX_IMAGES = 256
MAX_VISITED_DIRS = 10000
MAX_IMAGE_BYTES = 4 * 1024**3
MAX_LIST_BYTES = 4 * 1024**2
MAX_MEMBER_BYTES = 2 * 1024**2
SCAN_BUDGET = 35
MAX_DESKTOP_BYTES = 65536
MAX_DESKTOP_ENTRIES = 10000
MAX_ICON_PIXELS = 1024 * 1024

def appimage_header(path):
    with open(path, "rb") as fh:
        header = fh.read(16)
    return len(header) == 16 and header[:4] == b"\x7fELF" and header[8:11] in (b"AI\x01", b"AI\x02")


def read_entry(path):
    if not os.path.isfile(path):
        return {}
    with open(path, "rb") as fh:
        raw = fh.read(MAX_DESKTOP_BYTES + 1)
    return read_desktop(raw.decode("utf-8", "replace")) if len(raw) <= MAX_DESKTOP_BYTES else {}


def safe_icon(data):
    # Never install arbitrary SVG, XPM, or undecoded bytes. A generic icon is an acceptable fallback.
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        return b""
    if len(data) < 33 or data[12:16] != b"IHDR":
        return b""
    width = int.from_bytes(data[16:20], "big")
    height = int.from_bytes(data[20:24], "big")
    if width <= 0 or height <= 0 or width * height > MAX_ICON_PIXELS:
        return b""
    try:
        from PIL import Image
        with Image.open(io.BytesIO(data), formats=["PNG"]) as im:
            if im.width <= 0 or im.height <= 0 or im.width * im.height > MAX_ICON_PIXELS:
                return b""
            im.load()
            output = io.BytesIO()
            im.convert("RGBA").save(output, format="PNG")
            return output.getvalue() if output.tell() <= MAX_MEMBER_BYTES else b""
    except (ImportError, OSError, ValueError, SyntaxError):
        return b""
SYSTEM_APPS = ["/usr/share/applications", "/usr/local/share/applications", os.path.join(DATA, "flatpak/exports/share/applications"),
               "/var/lib/flatpak/exports/share/applications"]


def find_images(deadline=None):
    if deadline is None:
        deadline = time.monotonic() + SCAN_BUDGET
    seen, out = set(), []
    visited = 0
    for rel in SCAN:
        root = os.path.join(HOME, rel)
        if os.path.islink(root) or not os.path.isdir(root):
            continue
        base = root.rstrip("/").count("/")
        for dirpath, dirs, files in os.walk(root):
            visited += 1
            if visited > MAX_VISITED_DIRS or time.monotonic() >= deadline or len(out) >= MAX_IMAGES:
                return out
            if dirpath.count("/") - base >= MAX_DEPTH:
                dirs[:] = []
            dirs[:] = [d for d in dirs if not d.startswith(".") and d not in ("node_modules", "squashfs-root")]
            for f in files:
                if time.monotonic() >= deadline:
                    return out
                if f.lower().endswith(".appimage"):
                    candidate = os.path.join(dirpath, f)
                    if os.path.islink(candidate):
                        continue
                    p = os.path.realpath(candidate)
                    if os.path.commonpath([os.path.realpath(root), p]) != os.path.realpath(root):
                        continue
                    if any(ord(ch) < 32 or ord(ch) == 127 for ch in p) or any(ch in p for ch in (chr(92), chr(34), chr(96), chr(36), chr(37))):
                        continue
                    if p not in seen and os.path.isfile(p):
                        seen.add(p)
                        out.append(p)
                        if len(out) >= MAX_IMAGES:
                            return out
    return out


def read_desktop(text):
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    try:
        cp.read_string(text)
        return dict(cp["Desktop Entry"]) if cp.has_section("Desktop Entry") else {}
    except Exception:
        return {}


def existing_entries(deadline=None):
    """Exec paths and lower-case names of desktop entries that are not ours."""
    paths, names = set(), set()
    visited = 0
    for d in [APPS] + SYSTEM_APPS:
        if not os.path.isdir(d):
            continue
        for entry in os.scandir(d):
            visited += 1
            if visited > MAX_DESKTOP_ENTRIES or (deadline is not None and time.monotonic() >= deadline):
                raise TimeoutError("desktop entry scan incomplete")
            f = entry.name
            if not f.endswith(".desktop") or f.startswith(PREFIX):
                continue
            try:
                e = read_entry(os.path.join(d, f))
            except OSError:
                continue
            if e.get("Name"):
                names.add(e["Name"].strip().lower())
            for tok in re.findall(r'"([^"]+)"|(\S+)', e.get("Exec", "")):
                t = tok[0] or tok[1]
                if t.lower().endswith(".appimage"):
                    paths.add(os.path.realpath(os.path.expanduser(t)))
    return paths, names


def bounded_output(args, limit, timeout=12, deadline=None):
    """Read archive output with a hard memory cap and wall-clock deadline."""
    local_deadline = time.monotonic() + timeout
    deadline = min(deadline, local_deadline) if deadline is not None else local_deadline
    if deadline <= time.monotonic():
        raise subprocess.TimeoutExpired(args, timeout)
    data = bytearray()
    with subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as proc:
        try:
            with selectors.DefaultSelector() as sel:
                sel.register(proc.stdout, selectors.EVENT_READ)
                while True:
                    remaining = deadline - time.monotonic()
                    if remaining <= 0 or not sel.select(remaining):
                        raise subprocess.TimeoutExpired(args, timeout)
                    chunk = os.read(proc.stdout.fileno(), min(65536, limit + 1 - len(data)))
                    if not chunk:
                        break
                    data.extend(chunk)
                    if len(data) > limit:
                        raise subprocess.SubprocessError("archive metadata exceeds size limit")
            if proc.wait(timeout=max(0.01, deadline - time.monotonic())) != 0:
                raise subprocess.SubprocessError("archive reader failed")
            return bytes(data)
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()


def z_list(img, deadline=None):
    raw = bounded_output(["7z", "l", "-slt", "-ba", "--", img], MAX_LIST_BYTES, deadline=deadline)
    return [line[7:] for line in raw.decode("utf-8", "replace").splitlines() if line.startswith("Path = ")]


def z_cat(img, member, deadline=None):
    if not member or member.startswith("/") or ".." in member.split("/") or any(ord(ch) < 32 for ch in member):
        return b""
    return bounded_output(["7z", "e", "-so", "-ba", "-spd", "--", img, member], MAX_MEMBER_BYTES, deadline=deadline)


def z_file(img, member, names, depth=0, deadline=None):
    """Member bytes, following the symlinks AppImages use for .DirIcon and top-level icons."""
    data = z_cat(img, member, deadline=deadline)
    if 0 < len(data) < 256 and depth < 4 and not data.startswith(b"\x89PNG") and b"<" not in data:
        target = data.decode("utf-8", "replace").strip()
        cand = os.path.normpath(os.path.join(os.path.dirname(member), target)).lstrip("./")
        if cand in names:
            return z_file(img, cand, names, depth + 1, deadline=deadline)
    return data


def pick_icon(names, icon):
    if icon:
        for ext in (".png",):
            if icon + ext in names:
                return icon + ext
        best, bsize = None, -1
        for n in names:
            m = re.match(r"usr/share/icons/hicolor/(\d+)x\d+/apps/" + re.escape(icon) + r"\.png$", n)
            if m and int(m.group(1)) > bsize:
                best, bsize = n, int(m.group(1))
        if best:
            return best
    return ".DirIcon" if ".DirIcon" in names else None


def slug_of(img):
    base = re.sub(r"\.appimage$", "", os.path.basename(img), flags=re.I)
    s = re.sub(r"[^a-z0-9]+", "-", base.lower()).strip("-")
    return (s[:40] or "app") + "-" + hashlib.sha1(img.encode()).hexdigest()[:6]


def pretty_name(img):
    base = re.sub(r"\.appimage$", "", os.path.basename(img), flags=re.I)
    base = re.sub(r"[-_.]?(v?\d+(\.\d+)+.*|linux.*|x86[-_]64.*|amd64.*|aarch64.*)$", "", base, flags=re.I)
    return re.sub(r"[-_]+", " ", base).strip() or os.path.basename(img)


def esc(v):
    return str(v).replace("\r", " ").replace("\n", " ").strip()


def build(img, st, old_stamp, path, deadline=None):
    if not appimage_header(img):
        raise ValueError("invalid AppImage ELF header")
    stamp = "v2:%d:%d:%d:%d" % (st.st_size, st.st_mtime_ns, st.st_dev, st.st_ino)
    if old_stamp == stamp and os.path.exists(path):
        return "kept"
    names = z_list(img, deadline=deadline)
    if not names or "AppRun" not in names:
        raise ValueError("invalid AppImage archive or missing AppRun")
    inner = {}
    top = [n for n in names if "/" not in n and n.endswith(".desktop")]
    if top:
        inner = read_desktop(z_file(img, top[0], names, deadline=deadline).decode("utf-8", "replace"))
    slug = slug_of(img)
    icon_path = ""
    member = pick_icon(names, inner.get("Icon", ""))
    if member:
        data = z_file(img, member, names, deadline=deadline)
        data = safe_icon(data)
        ext = ".png"
        if data:
            os.makedirs(ICONS, exist_ok=True)
            icon_path = os.path.join(ICONS, slug + ext)
            fd, temp_icon = tempfile.mkstemp(prefix=".chameleon-icon-", dir=ICONS)
            try:
                with os.fdopen(fd, "wb") as fh:
                    fh.write(data)
                os.replace(temp_icon, icon_path)
            finally:
                if os.path.exists(temp_icon):
                    os.unlink(temp_icon)
    name = inner.get("Name") or pretty_name(img)
    lines = [
        "[Desktop Entry]",
        "Type=Application",
        "Name=" + esc(name),
        "Comment=" + esc(inner.get("Comment") or "AppImage · " + os.path.basename(img)),
        "Exec=\"%s\" %%U" % img.replace('"', '\\"'),
        "TryExec=" + img,
        "Icon=" + (icon_path or "application-x-executable"),
        "Terminal=" + ("true" if inner.get("Terminal", "").lower() == "true" else "false"),
        "Categories=" + esc(inner.get("Categories") or "Utility;"),
        "Keywords=appimage;" + esc(inner.get("Keywords", "")),
    ]
    if inner.get("StartupWMClass"):
        lines.append("StartupWMClass=" + esc(inner["StartupWMClass"]))
    lines += ["X-Chameleon-AppImage=" + img, "X-Chameleon-Stamp=" + stamp, ""]
    fd, tmp = tempfile.mkstemp(prefix=".chameleon-appimage-", dir=APPS)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines))
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    return "written"


def main():
    if not shutil.which("7z"):
        print("[!] appimage-sync: 7z not found (install 7zip)", file=sys.stderr)
        return 3
    os.makedirs(APPS, exist_ok=True)
    deadline = time.monotonic() + SCAN_BUDGET
    mine = {}
    for index, entry in enumerate(os.scandir(APPS)):
        if index >= MAX_DESKTOP_ENTRIES or time.monotonic() >= deadline:
            print(json.dumps({"partial": True, "error": "managed desktop entry scan incomplete"}))
            return 4
        f = entry.name
        if f.startswith(PREFIX) and f.endswith(".desktop"):
            try:
                e = read_entry(os.path.join(APPS, f))
            except OSError:
                e = {}
            mine[f] = e
    try:
        paths, names = existing_entries(deadline)
    except (OSError, TimeoutError) as err:
        print(json.dumps({"partial": True, "error": str(err)}))
        return 4
    result = {"written": [], "kept": [], "skipped": [], "removed": [], "chmod": [], "partial": False}
    wanted = set()
    images = find_images(deadline)
    result["partial"] = len(images) >= MAX_IMAGES or time.monotonic() >= deadline
    for img in images:
        if time.monotonic() >= deadline:
            result["partial"] = True
            break
        fname = PREFIX + slug_of(img) + ".desktop"
        if img in paths:
            result["skipped"].append(img)
            continue
        path = os.path.join(APPS, fname)
        old = mine.get(fname, {})
        # an app that already has its own entry (installed copy) keeps it; ours would only duplicate it
        if not old and pretty_name(img).lower() in names:
            result["skipped"].append(img)
            continue
        try:
            st = os.stat(img, follow_symlinks=False)
            if not stat.S_ISREG(st.st_mode) or st.st_uid != os.getuid() or st.st_size > MAX_IMAGE_BYTES or not st.st_mode & stat.S_IXUSR:
                # Only scan owned, bounded, already executable regular files.
                result["skipped"].append(img)
                continue
            status = build(img, st, old.get("X-Chameleon-Stamp", ""), path, deadline=deadline)
            with open(path, encoding="utf-8") as fh:
                if read_desktop(fh.read()).get("Name", "").strip().lower() in names and not old:
                    os.remove(path)
                    result["skipped"].append(img)
                    continue
            wanted.add(fname)
            result[status].append(img)
        except (OSError, ValueError, subprocess.SubprocessError) as err:
            result["skipped"].append(img + " (" + str(err) + ")")
    for f, e in mine.items():
        if time.monotonic() >= deadline:
            result["partial"] = True
            break
        if f in wanted:
            continue
        img = e.get("X-Chameleon-AppImage", "")
        # keep an entry whose image still exists outside the scan folders; drop it when the image is gone
        # or when the image now has a desktop entry of its own
        if img and os.path.isfile(img) and os.access(img, os.X_OK) and img not in paths:
            # Keep existing valid entries when an incomplete scan did not reach them.
            try:
                if not os.path.islink(img) and appimage_header(img):
                    continue
            except OSError:
                pass
        try:
            os.remove(os.path.join(APPS, f))
            icon = e.get("Icon", "")
            if icon and os.path.dirname(os.path.abspath(icon)) == os.path.abspath(ICONS) and os.path.isfile(icon):
                os.remove(icon)
            result["removed"].append(img or f)
        except OSError:
            pass
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    sys.exit(main())
