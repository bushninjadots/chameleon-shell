#!/usr/bin/env python3
"""Chameleon · tools/make-panels.py — joins 2 to 6 pictures into one wallpaper.
  make-panels.sh <layout> <output> <img1> <img2> [img3 ...] [options]
Layouts:
  mosaic    rows of whole pictures, cutting off as little as possible
  feature   the first picture large, the others beside it
  strips    upright panels side by side
  shards    slanted panels side by side
  slice     upright panels, every other one lower
  portal    a framed row over a blurred copy of the first picture
  rails     narrow rails with black and red caps on paper
  glitch    upright panels with torn, stepped edges
  editorial slanted ribbons with room between them
  diamond   diamonds over the first picture
  prism     floating slanted planes on paper
Options:
  --size WxH      canvas size (default: the focused monitor, else 1920x1080)
  --gap PX        space between the pictures, as on a 1080 px high screen (default: 12)
  --angle DEG     slant of shards, editorial and prism (default: 10)
  --border WHAT   line around each picture: none (default), auto, or a colour
  --bg WHAT       auto (default: what suits the layout), dark, light, blur, tint, or a colour
  --place N:X,Y,Z picture N (from 1) shows the spot X,Y (0 to 1 across it) in the middle of its panel, Z times enlarged.
                  Without it the part with the subject is chosen.
  --json          print one line: {"panels":[{"image","points","x","y","zoom","across","down","stretch","small"}],"backdrop"}
                  points: the panel in fractions of the canvas; across/down: the whole picture's size there, likewise;
                  stretch: how much it is enlarged, over 1.8 looks soft; small: a stored copy
  --draft         work from small stored copies, for a preview
"""
import colorsys, concurrent.futures, hashlib, itertools, json, math, os, pathlib, re, subprocess, sys, threading

CACHE = pathlib.Path(os.environ.get("XDG_CACHE_HOME") or pathlib.Path.home() / ".cache") / "chameleon/collage"
HELPER = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share") / "chameleon/subject"
TOOLS = pathlib.Path(__file__).resolve().parent
DARK, LIGHT, INK, RED = "#0b0d11", "#eee9df", "#08090b", "#a30e1d"
MOST, STORED, CELLS = 6, 1600, 32                             # pictures; px of a stored copy; the map of where the subject is
SHAPE_VERSION = "2"

class Refused(Exception): pass

def magick(args, data=None):
    try: r = subprocess.run(["magick"] + args, input=data, stdin=subprocess.DEVNULL if data is None else None, capture_output=True)
    except FileNotFoundError: raise Refused("Collages need ImageMagick (magick).")
    if r.returncode: raise Refused((r.stderr.decode("utf-8", "replace").strip().splitlines() or ["ImageMagick could not do that."])[-1])
    return r.stdout

# ── what is known about a picture: its size, colour, where its subject is, and a small copy. Stored by path, date and size ──
def subject_map(rgb320):
    """32 x 32 weights, from the subject finder when it is installed (tools/subject-helper.sh)."""
    model = HELPER / "u2netp.onnx"
    if not model.is_file(): return None
    for python in (HELPER / "venv/bin/python", sys.executable):
        try: r = subprocess.run([str(python), str(TOOLS / "find-subject.py"), str(model)], input=rgb320, capture_output=True, timeout=60)
        except (OSError, subprocess.TimeoutExpired): continue
        if r.returncode == 0 and len(r.stdout) == 320 * 320:
            m, step = r.stdout, 320 // CELLS
            cells = [sum(sum(m[(y * step + j) * 320 + x * step:(y * step + j) * 320 + x * step + step]) for j in range(step)) / step / step
                     for y in range(CELLS) for x in range(CELLS)]
            return [round(v) for v in cells] if sum(cells) > 255 * len(cells) * 0.006 else None
    return None

def detail_map(rgb):
    """The same without it: what differs from the edge of the picture and from its neighbours, the middle first."""
    n, at = CELLS, lambda x, y: rgb[(y * CELLS + x) * 3:(y * CELLS + x) * 3 + 3]
    rim = [at(x, y) for x in range(n) for y in range(n) if x in (0, n - 1) or y in (0, n - 1)]
    mean = [sum(p[c] for p in rim) / len(rim) for c in range(3)]
    far = lambda a, b: sum(abs(p - q) for p, q in zip(a, b)) / 3
    out = []
    for y in range(n):
        for x in range(n):
            p = at(x, y)
            edge = far(p, at(min(n - 1, x + 1), y)) + far(p, at(x, min(n - 1, y + 1)))
            middle = 1.2 - 0.7 * math.hypot((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5) / 0.71
            out.append((far(p, mean) + 1.5 * edge) * middle)
    floor = sum(out) / len(out) * 0.7
    return [round(max(0, v - floor)) for v in out]

def known(path):
    try: st = os.stat(path)
    except OSError: raise Refused(f"{os.path.basename(path)} is not there any more.")
    finder = "subject" if (HELPER / "u2netp.onnx").is_file() else "detail"
    key = hashlib.sha1(f"{SHAPE_VERSION}\n{os.path.abspath(path)}\n{st.st_mtime_ns}\n{st.st_size}\n{finder}".encode()).hexdigest()[:24]
    note, small = CACHE / f"{key}.json", CACHE / f"{key}.jpg"
    try:
        info = json.loads(note.read_text())
        if small.is_file():
            os.utime(note); os.utime(small)
            return info | {"small": str(small)}
    except (OSError, ValueError): pass
    name = os.path.basename(path)
    try:
        w, h, turned = magick(["identify", "-ping", "-format", "%w %h %[orientation]\n", path + "[0]"]).decode().split("\n")[0].split(" ")[:3]
        w, h = int(w), int(h)
        if turned.startswith(("Left", "Right")): w, h = h, w
        CACHE.mkdir(parents=True, exist_ok=True)
        part = CACHE / f".{key}.{os.getpid()}.{threading.get_ident()}.jpg"
        hint = ["-define", f"jpeg:size={STORED * 2}x{STORED * 2}"] if max(w, h) > STORED * 2 else []        # reads a large JPEG faster
        rgb = magick([*hint, path + "[0]", "-auto-orient", "-background", DARK, "-alpha", "remove", "-colorspace", "sRGB",
                      "-resize", f"{STORED}x{STORED}>", "-strip", "-quality", "92", "-write", f"jpg:{part}", "-resize", "320x320!", "-type", "TrueColor", "-depth", "8", "rgb:-"])
        tiny = magick(["-size", "320x320", "-depth", "8", "rgb:-", "-filter", "Box", "-resize", f"{CELLS}x{CELLS}!", "-depth", "8", "rgb:-"], rgb)
    except (Refused, ValueError) as e:
        if "ImageMagick (magick)" in str(e): raise
        raise Refused(f"{name} cannot be read.")
    sure = subject_map(rgb)
    info = {"w": w, "h": h, "sure": bool(sure), "map": sure or detail_map(tiny), "mean": [sum(tiny[c::3]) // (CELLS * CELLS) for c in range(3)]}
    os.replace(part, small)
    part = part.with_suffix(".json"); part.write_text(json.dumps(info)); os.replace(part, note)
    for old in sorted(CACHE.glob("[!.]*"), key=lambda p: p.stat().st_mtime, reverse=True)[160:]: old.unlink(missing_ok=True)
    return info | {"small": str(small)}

# the middle of the best window of a given share of the picture, along one side
def aim(weights, share):
    n, total = len(weights), sum(weights)
    if share >= 0.999 or total <= 0: return 0.5
    centre = sum(v * (i + 0.5) for i, v in enumerate(weights)) / total / n
    def inside(a, b): return sum(v * max(0.0, min(b, i + 1) - max(a, i)) for i, v in enumerate(weights))
    spots = [share / 2 + (1 - share) * k / 48 for k in range(49)]
    return max(spots, key=lambda c: inside((c - share / 2) * n, (c + share / 2) * n) / total - 0.25 * abs(c - centre) - 0.02 * abs(c - 0.5))

# ── layouts: panels as corner points in pixels of a W x H canvas ──
def rect(x, y, w, h): return [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]

def rows_of(count, rows):
    return [cut for cut in itertools.product(range(1, count + 1), repeat=rows) if sum(cut) == count]

def layout(mode, W, H, gap, slant, shapes):
    """→ panels [(picture, points)], blocks [(colour, points)], backdrop picture or None, ground"""
    n, u = len(shapes), min(W, H) / 1080
    panels, blocks = [], []
    lean = math.tan(math.radians(slant))
    if mode == "mosaic":
        best = None
        for rows in range(1, n + 1):
            for cut in rows_of(n, rows):
                at, highs, wide = 0, [], []
                for c in cut:
                    row = [min(2.6, max(0.45, a)) for a in shapes[at:at + c]]; at += c
                    room = W - gap * (c - 1)
                    highs.append(room / sum(row)); wide.append([room * a / sum(row) for a in row])
                fit = (H - gap * (rows - 1)) / sum(highs)
                cost = abs(math.log(fit)) + 0.12 * max(0, max(highs) / min(highs) - 1.6)
                if best is None or cost < best[0]: best = (cost, [h * fit for h in highs], wide)
        y = i = 0
        for h, row in zip(best[1], best[2]):
            x = 0
            for w in row: panels.append((i, rect(x, y, w, h))); x += w + gap; i += 1
            y += h + gap
    elif mode == "feature":
        columns = 2 if n > 4 else 1
        big = (W - gap) * (0.5 if n == 2 else 0.56 if columns == 2 else 0.64)
        panels.append((0, rect(0, 0, big, H)))
        side, w = n - 1, (W - big - gap * columns) / columns
        left = [side] if columns == 1 else [side // 2, side - side // 2]
        i = 1
        for c, count in enumerate(left):
            h = (H - gap * (count - 1)) / count
            for k in range(count): panels.append((i, rect(big + gap + c * (w + gap), k * (h + gap), w, h))); i += 1
    elif mode == "strips":
        w = (W - gap * (n - 1)) / n
        panels = [(i, rect(i * (w + gap), 0, w, H)) for i in range(n)]
    elif mode == "shards":
        skew = lean * H
        w = (W + abs(skew) - gap * (n - 1)) / n
        for i in range(n):
            a = -abs(skew) / 2 + i * (w + gap) - (W if i == 0 else 0)
            b = -abs(skew) / 2 + i * (w + gap) + w + (W if i == n - 1 else 0)
            panels.append((i, [(a + skew / 2, 0), (b + skew / 2, 0), (b - skew / 2, H), (a - skew / 2, H)]))
    elif mode == "slice":
        w, step, edge = (W - gap * (n + 1)) / n, 0.075 * H, max(gap, 24 * u)
        h = H - 2 * edge - step
        panels = [(i, rect(gap + i * (w + gap), edge + step * (i % 2), w, h)) for i in range(n)]
    elif mode == "portal":
        w, h, m = W * 0.70, H * 0.80, n - 1
        t = (w - gap * (m - 1)) / m
        panels = [(i + 1, rect((W - w) / 2 + i * (t + gap), (H - h) / 2, t, h)) for i in range(m)]
        return panels, blocks, 0, "blur"
    elif mode == "rails":
        between = max(gap, 10 * u)
        w = min((W * 0.90 - between * (n - 1)) / n, H * 0.62)
        x, h, step = (W - w * n - between * (n - 1)) / 2, H * 0.80, H * 0.10
        for i in range(n):
            y, low = (H - h - step) / 2 + step * (i % 2), i % 2
            black, red = h * 0.09, h * 0.035
            top = y if low else y + black + red
            panels.append((i, rect(x, top, w, h - black - red)))
            blocks.append((INK, rect(x, y + h - black if low else y, w, black)))
            blocks.append((RED, rect(x, y + h - black - red if low else y + black, w, red)))
            x += w + between
        return panels, blocks, None, LIGHT
    elif mode == "glitch":
        h, group, steps = H * 0.84, W * 0.84, 14
        w = (group - gap * (n - 1)) / n
        jag, x0 = min(w * 0.10, 34 * u), (W - group) / 2
        torn = [[jag * ((k * 7 + e * 5 + k * k * 3) % 5 - 2) / 2 for k in range(steps)] for e in range(n + 1)]     # neighbours share an edge
        for i in range(n):
            x, y = x0 + i * (w + gap), (H - h) / 2 + H * 0.03 * (1 if i % 2 else -1)
            right = [(x + w + torn[i + 1][k // 2], y + h * ((k + 1) // 2) / steps) for k in range(steps * 2)]
            left = [(x + torn[i][k // 2], y + h * ((k + 1) // 2) / steps) for k in range(steps * 2)]
            panels.append((i, right + left[::-1]))
    elif mode == "editorial":
        skew = lean * H
        space = max(gap * 2.5, W * 0.10 / n)
        w = max(W * 0.05, (W - abs(skew) - space * (n + 1)) / n)
        for i in range(n):
            x = space + abs(skew) / 2 + i * (w + space)
            panels.append((i, [(x - skew / 2, 0), (x + w - skew / 2, 0), (x + w + skew / 2, H), (x + skew / 2, H)]))
    elif mode == "diamond":
        m = n - 1
        d = H * 0.88 if m == 1 else min(H * 0.92 / 1.5, W * 0.94 * 2 / (m + 1))
        inner = d / 2 - gap / 1.4142
        for i in range(m):
            cx, cy = W / 2 + (i - (m - 1) / 2) * d / 2, H / 2 + (0 if m == 1 else d / 4 * (1 if i % 2 else -1))
            panels.append((i + 1, [(cx, cy - inner), (cx + inner, cy), (cx, cy + inner), (cx - inner, cy)]))
        return panels, blocks, 0, "dim"
    elif mode == "prism":
        columns = 1 if n <= 3 else 2
        rows, space = math.ceil(n / columns), max(gap, 10 * u)
        edge = space * 2
        h = (H - 2 * edge - space * (rows - 1)) / rows
        skew = h * min(0.42, max(0.10, abs(lean)))
        i = 0
        for r in range(rows):
            here = min(columns, n - i)
            wide = W * (0.74 if columns == 1 else 0.88)
            start = edge + (W - 2 * edge - wide) * (r / max(1, rows - 1))
            w = (wide + skew * (here - 1) - space * (here - 1)) / here
            for c in range(here):
                x, y = start + c * (w - skew + space), edge + r * (h + space)
                panels.append((i, [(x + skew, y), (x + w, y), (x + w - skew, y + h), (x, y + h)])); i += 1
        return panels, blocks, None, LIGHT
    return panels, blocks, None, DARK

def clip(points, W, H):
    for axis, limit, keep_above in ((0, 0, True), (0, W, False), (1, 0, True), (1, H, False)):
        out = []
        for i, b in enumerate(points):
            a = points[i - 1]
            ina, inb = [(p[axis] >= limit) if keep_above else (p[axis] <= limit) for p in (a, b)]
            if ina != inb:
                t = (limit - a[axis]) / (b[axis] - a[axis])
                out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            if inb: out.append(b)
        points = out
    return points

UPRIGHT = ("strips", "shards", "slice", "glitch", "editorial", "rails", "feature", "portal", "diamond")      # on a tall screen these lie down

def plan(mode, W, H, gap, slant, border, infos, places):
    shapes = [i["w"] / i["h"] for i in infos]
    lying = H > W and mode in UPRIGHT
    if gap == 0 and mode in ("strips", "shards", "mosaic", "feature"): gap = -1                     # overlapped by a pixel: no seam of the ground shows
    a, b = (H, W) if lying else (W, H)
    panels, blocks, backdrop, ground = layout(mode, a, b, gap, slant, shapes)
    if lying:
        turn = lambda pts: [(y, x) for x, y in pts]
        panels, blocks = [(i, turn(p)) for i, p in panels], [(c, turn(p)) for c, p in blocks]
    if backdrop is not None: panels.insert(0, (backdrop, rect(0, 0, W, H)))
    out = []
    for i, raw in panels:
        points, info = clip(raw, W, H), infos[i]
        x0, y0 = math.floor(min(p[0] for p in points) + 1e-6), math.floor(min(p[1] for p in points) + 1e-6)
        x1, y1 = math.ceil(max(p[0] for p in points) - 1e-6), math.ceil(max(p[1] for p in points) - 1e-6)
        w, h = max(1, x1 - x0), max(1, y1 - y0)
        px, py, zoom = places.get(i, (None, None, 1.0))
        scale = max(w / info["w"], h / info["h"]) * zoom
        sx, sy = w / scale / info["w"], h / scale / info["h"]                              # the share of the picture that shows
        if px is None:
            cells = info["map"]
            px = aim([sum(cells[c::CELLS]) for c in range(CELLS)], sx)
            rows = [sum(cells[r * CELLS:(r + 1) * CELLS]) * (1.5 - r / CELLS) for r in range(CELLS)]                 # heads before feet
            py, high = aim(rows, sy), [r for r, v in enumerate(rows) if v > 0.12 * max(rows)]
            if info["sure"] and (high[-1] + 1 - high[0]) / CELLS > sy: py = (high[0] - 0.8) / CELLS + sy / 2         # taller than the panel: from its top down
        px, py = min(1 - sx / 2, max(sx / 2, px)), min(1 - sy / 2, max(sy / 2, py))
        out.append({"image": i, "raw": raw, "points": points, "box": (x0, y0, w, h), "x": px, "y": py, "zoom": zoom, "shows": (sx, sy), "scale": scale})
    return out, blocks, backdrop, ground

# ── drawing ──
def poly(points, x0=0, y0=0): return "polygon " + " ".join(f"{x - x0 - 0.5:.2f},{y - y0 - 0.5:.2f}" for x, y in points)
def upright(points, box): return all(min(abs(x - box[0]), abs(x - box[0] - box[2])) < 0.75 and min(abs(y - box[1]), abs(y - box[1] - box[3])) < 0.75 for x, y in points)

def tint(infos):
    r, g, b = (sum(i["mean"][c] for i in infos) / len(infos) / 255 for c in range(3))
    hue, _, sat = colorsys.rgb_to_hls(r, g, b)
    return "#%02x%02x%02x" % tuple(round(v * 255) for v in colorsys.hls_to_rgb(hue, 0.13, min(0.45, sat + 0.1)))

def draw(out, W, H, panels, blocks, backdrop, ground, border, infos, paths, draft):
    u = min(W, H) / 1080
    soft = ["-resize", f"{max(2, W // 8)}x{max(2, H // 8)}^", "-gravity", "center", "-extent", f"{max(2, W // 8)}x{max(2, H // 8)}", "+gravity",
            "-blur", f"0x{max(2, H / 8 * 0.035):.1f}", "-resize", f"{W}x{H}!", "-brightness-contrast", "-18x-8"]
    cmd = ["(", infos[0]["small"], *soft, ")"] if ground == "blur" and backdrop is None else ["-size", f"{W}x{H}", f"xc:{DARK if ground in ('blur', 'dim') else ground}"]
    cmd += ["-colorspace", "sRGB", "-type", "TrueColor"]
    bright = False
    if border == "auto":
        if backdrop is None and ground.startswith("#") and len(ground) == 7: bright = sum(int(ground[k:k + 2], 16) for k in (1, 3, 5)) > 380
        border = "#171719" if bright else "#e8e5de"
    for p in panels:
        i, (x0, y0, w, h), info = p["image"], p["box"], infos[p["image"]]
        source = info["small"] if draft or (i == backdrop and ground == "blur") else paths[i] + "[0]"
        sw = max(1, round(p["shows"][0] * info["w"])) if source != info["small"] else None
        cmd += ["(", source, "-auto-orient", "-background", DARK, "-alpha", "remove", "-colorspace", "sRGB"]
        if sw: size = info["w"], info["h"]
        else:
            k = min(1.0, STORED / max(info["w"], info["h"])); size = max(1, round(info["w"] * k)), max(1, round(info["h"] * k))
        cw, ch = max(1, min(size[0], round(p["shows"][0] * size[0]))), max(1, min(size[1], round(p["shows"][1] * size[1])))
        cx, cy = round(p["x"] * size[0] - cw / 2), round(p["y"] * size[1] - ch / 2)
        cx, cy = max(0, min(size[0] - cw, cx)), max(0, min(size[1] - ch, cy))
        cmd += ["-crop", f"{cw}x{ch}+{cx}+{cy}", "+repage"]
        if i == backdrop:
            cmd += soft if ground == "blur" else ["-resize", f"{W}x{H}!", "-brightness-contrast", "-22x-6"]
        else: cmd += ["-resize", f"{w}x{h}!"]
        if i != backdrop and not upright(p["points"], p["box"]):
            cmd += ["(", "-size", f"{w}x{h}", "xc:black", "-fill", "white", "-draw", poly(p["points"], x0, y0), ")", "-alpha", "off", "-compose", "CopyOpacity", "-composite", "-compose", "Over"]
        cmd += [")", "-geometry", f"+{x0}+{y0}", "-composite"]
    for colour, points in blocks: cmd += ["-stroke", "none", "-fill", colour, "-draw", poly(points)]
    if border != "none":
        cmd += ["-stroke", border, "-strokewidth", f"{max(1.0, 2.5 * u):.2f}", "-fill", "none"]
        for p in panels:
            if p["image"] != backdrop: cmd += ["-draw", poly(p["raw"])]
    ext = os.path.splitext(out)[1].lower()
    if ext in (".jpg", ".jpeg"): cmd += ["-quality", "88" if draft else "95"]
    folder = os.path.dirname(os.path.abspath(out)); os.makedirs(folder, exist_ok=True)
    part = os.path.join(folder, f".collage-{os.getpid()}{ext or '.png'}")
    try: magick(cmd + ["-strip", part]); os.chmod(part, 0o644); os.replace(part, out)
    finally:
        if os.path.exists(part): os.unlink(part)

def monitor():
    try:
        found = [m for m in json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, timeout=5).stdout) if not m.get("disabled")]
        m = next((m for m in found if m.get("focused")), found[0])
        w, h = int(m["width"]), int(m["height"])
        return (h, w) if int(m.get("transform", 0)) % 2 else (w, h)
    except Exception: return 1920, 1080

MODES = ("mosaic", "feature", "strips", "shards", "slice", "portal", "rails", "glitch", "editorial", "diamond", "prism")
COLOUR = re.compile(r"#[0-9a-fA-F]{6}")
def usage(line): print(line, file=sys.stderr); sys.exit(2)

def main(argv):
    if not argv or argv[0] in ("-h", "--help"): print(__doc__.split("\n", 1)[1]); return 0 if argv else 2
    if len(argv) < 4: usage(__doc__.split("\n", 1)[1])
    mode, out, rest = argv[0], argv[1], argv[2:]
    if mode not in MODES: usage(f"unknown layout '{mode}' (expected {', '.join(MODES)})")
    size, gap, slant, border, bg, places, paths, as_json, draft = None, 12.0, 10.0, "none", "auto", {}, [], False, False
    while rest:
        arg = rest.pop(0)
        if arg == "--json": as_json = True; continue
        if arg == "--draft": draft = True; continue
        if arg not in ("--size", "--gap", "--angle", "--border", "--bg", "--place"): paths.append(arg); continue
        value = rest.pop(0) if rest else ""
        try:
            if arg == "--size":
                m = re.fullmatch(r"(\d{2,5})x(\d{2,5})", value); size = int(m[1]), int(m[2])
            elif arg == "--gap": gap = min(200.0, max(0.0, float(value)))
            elif arg == "--angle": slant = min(35.0, max(-35.0, float(value)))
            elif arg == "--border":
                if value not in ("none", "auto") and not COLOUR.fullmatch(value): raise ValueError
                border = value
            elif arg == "--bg":
                if value not in ("auto", "dark", "light", "blur", "tint") and not COLOUR.fullmatch(value): raise ValueError
                bg = value
            else:
                m = re.fullmatch(r"(\d):([\d.]+),([\d.]+),([\d.]+)", value)
                places[int(m[1]) - 1] = (float(m[2]), float(m[3]), min(6.0, max(1.0, float(m[4]))))
        except (TypeError, ValueError): usage(f"invalid {arg}: {value}")
    if not 2 <= len(paths) <= MOST: usage(f"need 2 to {MOST} pictures")
    W, H = size or monitor()
    with concurrent.futures.ThreadPoolExecutor(3) as pool: infos = list(pool.map(known, paths))
    panels, blocks, backdrop, ground = plan(mode, W, H, gap * min(W, H) / 1080, slant, border, infos, places)
    if backdrop is None and bg != "auto": ground = {"dark": DARK, "light": LIGHT, "tint": tint(infos)}.get(bg, bg)
    draw(out, W, H, panels, blocks, backdrop, ground, border, infos, paths, draft)
    if as_json:
        print(json.dumps({"backdrop": backdrop, "panels": [{"image": p["image"], "points": [[round(x / W, 5), round(y / H, 5)] for x, y in p["points"]],
            "x": round(p["x"], 5), "y": round(p["y"], 5), "zoom": p["zoom"], "small": infos[p["image"]]["small"], "stretch": round(p["scale"], 3),
            "across": round(infos[p["image"]]["w"] * p["scale"] / W, 5), "down": round(infos[p["image"]]["h"] * p["scale"] / H, 5)} for p in panels]}, separators=(",", ":")))
    else: print(f"Made {os.path.basename(out)} ({W} × {H})")
    return 0

if __name__ == "__main__":
    try: sys.exit(main(sys.argv[1:]))
    except Refused as e: print(e, file=sys.stderr); sys.exit(1)
