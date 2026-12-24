#!/usr/bin/env python3
# Chameleon · tools/sleeper-figure.py — turns a picture into a figure of ash (lock/SleeperFigure.qml), in place of the one before.
#   sleeper-figure.py list                        the figures there are, and which one is worn
#   sleeper-figure.py make <picture> [name]       build one from a PNG, JPEG, WebP, BMP or GIF, and wear it
#   sleeper-figure.py eyes <id> [x1 y1 x2 y2]     where its eyes glow, 0..1 across the figure; none given: no eyes
#   sleeper-figure.py remove <id>                 delete it; the Sleeper himself (tools/sleeper-install.sh) comes back, if he is installed
# One JSON line on stdout: {"ok":true,"worn":id,"figures":[{id,name,thumb,eyes}]} or {"ok":false,"error":…}. Everything stays in
# $XDG_DATA_HOME/chameleon: figures/<id>.png (the grains), .json, .thumb.png; sleeper-figure.png.ok says which one is worn.
# Needs ImageMagick. The grains: two pixels each, as sleeper-grains.vert reads them.
import fcntl, itertools, json, os, pathlib, random, re, shutil, struct, subprocess, sys, time, zlib

DATA = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share") / "chameleon"
DIR, ORIGINAL, WORN = DATA / "figures", DATA / "sleeper-figure.png", DATA / "sleeper-figure.png.ok"
ID = re.compile(r"[a-z0-9][a-z0-9-]{0,47}")
WIDE, HIGH, BLOCK, DARK = 1024, 893, 16000, 9                 # the file; grains in a draw; draws of the dark behind him
ASPECT = 1200 / 720                                          # Sleeper.js
LOOK = 640                                                   # px: the picture is read at this size
KINDS = [(b"\x89PNG\r\n\x1a\n", "png"), (b"\xff\xd8\xff", "jpeg"), (b"BM", "bmp"), (b"GIF8", "gif")]

class Refused(Exception): pass

def clamp(v, a=0.0, b=1.0): return a if v < a else b if v > b else v
def ss(a, b, v):
    t = clamp((v - a) / (b - a)); return t * t * (3 - 2 * t)

def magick(args, data=None):
    tool = shutil.which("magick")
    if not tool: raise Refused("ImageMagick is missing: install imagemagick")
    try:
        r = subprocess.run([tool, "-limit", "memory", "512MiB", "-limit", "map", "1GiB", "-limit", "width", "20KP", "-limit", "height", "20KP", "-limit", "time", "30"] + args,
                           input=data, stdin=subprocess.DEVNULL if data is None else None, capture_output=True, timeout=40)
    except subprocess.TimeoutExpired: raise Refused("That picture took too long to read")
    if r.returncode or not r.stdout: raise Refused("That picture can't be read")
    return r.stdout

def pam(raw):
    head, _, body = raw.partition(b"ENDHDR\n")
    f = dict(l.split(None, 1) for l in head.decode("ascii", "replace").splitlines() if " " in l)
    w, h, d = int(f["WIDTH"]), int(f["HEIGHT"]), int(f["DEPTH"])
    if len(body) < w * h * d: raise Refused("That picture can't be read")
    return w, h, d, body
def grey(px, w, h, args): return magick(["-size", f"{w}x{h}", "-depth", "8", "gray:-"] + args + ["-depth", "8", "gray:-"], bytes(px))

def kind(path):
    with open(path, "rb") as f: head = f.read(16)
    for magic, name in KINDS:
        if head.startswith(magic): return name
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP": return "webp"
    raise Refused("Use a PNG, JPEG, WebP, BMP or GIF picture")

# what belongs to the subject, 0..255 per pixel: its own transparency, else everything the plain border colour doesn't reach,
# else the whole picture with soft edges
def subject(w, h, d, px):
    n = w * h
    if d == 4:
        a = px[3::4]
        if n * 0.03 < sum(1 for v in a if v < 128) < n * 0.998: return bytearray(a), "cutout"
    R, G, B = px[0::d], px[1::d], px[2::d]
    rim = [x for x in range(w)] + [n - w + x for x in range(w)] + [y * w for y in range(h)] + [y * w + w - 1 for y in range(h)]
    mid = [sorted(c[i] for i in rim)[len(rim) // 2] for c in (R, G, B)]
    far = lambda i: max(abs(R[i] - mid[0]), abs(G[i] - mid[1]), abs(B[i] - mid[2]))
    seen, todo = bytearray(n), [i for i in rim if far(i) < 40]
    plain = len(todo) / len(rim)
    for i in todo: seen[i] = 1
    while todo:
        i = todo.pop(); x = i % w
        for j in (i - 1 if x else -1, i + 1 if x < w - 1 else -1, i - w, i + w):
            if 0 <= j < n and not seen[j] and far(j) < 46 and max(abs(R[i] - R[j]), abs(G[i] - G[j]), abs(B[i] - B[j])) < 13:
                seen[j] = 1; todo.append(j)
    gone = sum(seen) / n
    if plain > 0.55 and 0.05 < gone < 0.9985:
        m = whole_parts(seen, w, h)                           # a light background leaves a bright line around the subject: take it off
        return (bytearray(grey(m, w, h, ["-morphology", "Erode", "Disk:3.5"])) if sum(mid) > 330 else m), "plain"
    m = bytearray(n)
    for y in range(h):
        v = abs(2 * (y + 0.5) / h - 1) ** 3
        for x in range(w): m[y * w + x] = int(255 * (1 - ss(0.45, 0.95, abs(2 * (x + 0.5) / w - 1) ** 3 + v)))
    return m, "whole"

# the subject without the specks around it: pieces under a thirtieth of the largest go
def whole_parts(seen, w, h):
    n, part, sizes = w * h, [0] * (w * h), [0]
    for s in range(n):
        if seen[s] or part[s]: continue
        me = len(sizes); part[s] = me; todo, size = [s], 0
        while todo:
            i = todo.pop(); size += 1; x = i % w
            for j in (i - 1 if x else -1, i + 1 if x < w - 1 else -1, i - w, i + w):
                if 0 <= j < n and not seen[j] and not part[j]: part[j] = me; todo.append(j)
        sizes.append(size)
    least = max(sizes) / 30
    return bytearray(255 if p and sizes[p] >= least else 0 for p in part)

def look(src, crop=None):
    cut = ["-crop", crop, "+repage"] if crop else []
    w, h, d, px = pam(magick([src, "-auto-orient", "-colorspace", "sRGB"] + cut + ["-resize", f"{LOOK}x{LOOK}>", "-depth", "8", "pam:-"]))
    if d < 3:                                                 # grey, with or without transparency
        px = b"".join(bytes([px[i], px[i], px[i], px[i + 1] if d == 2 else 255]) for i in range(0, w * h * d, d)); d = 4
    return w, h, d, px

def grains(path):
    src = f"{kind(path)}:{path}[0]"
    w, h, d, px = look(src)
    if min(w, h) < 48: raise Refused("That picture is too small: use one of at least 48 pixels")
    mask, how = subject(w, h, d, px)
    box = [i for i in range(w * h) if mask[i] > 127]
    if box and how != "whole":                                # a small subject in a large picture: read that part again, closer
        l, r, t, b = min(i % w for i in box), max(i % w for i in box) + 1, box[0] // w, box[-1] // w + 1
        if max((r - l) / w, (b - t) / h) < 0.6:
            W, H = (int(v) for v in magick([src, "-auto-orient", "-format", "%w %h", "info:-"]).split()[:2])
            f, m = W / w, max(r - l, b - t) * 0.12 + 2
            x0, y0, x1, y1 = max(0, l - m), max(0, t - m), min(w, r + m), min(h, b + m)
            near = look(src, f"{int((x1 - x0) * f)}x{int((y1 - y0) * f)}+{int(x0 * f)}+{int(y0 * f)}")
            if min(near[:2]) >= 24:
                closer, how2 = subject(*near)
                if how2 == how: (w, h, d, px), mask = near, closer
    n = w * h
    inside = [i for i in range(n) if mask[i] > 127]
    if len(inside) < max(60, n * 0.004): raise Refused("No clear subject found: use a picture with a plain or see-through background")
    lum = bytes((px[i * d] * 54 + px[i * d + 1] * 183 + px[i * d + 2] * 19) >> 8 for i in range(n))
    order = sorted(lum[i] for i in inside)
    lo, hi = order[int(len(order) * 0.03)], order[int(len(order) * 0.98)]
    flat = hi - lo < 26
    if not flat:                                              # bring the small shapes out, then use the whole range
        fill = order[len(order) // 2]
        lum = grey(bytes(lum[i] if mask[i] > 127 else fill for i in range(n)), w, h, ["-clahe", "25x25%+128+2.2"])
        order = sorted(lum[i] for i in inside); lo, hi = order[int(len(order) * 0.03)], order[int(len(order) * 0.985)]
    soft = grey(mask, w, h, ["-virtual-pixel", "black", "-blur", f"0x{max(w, h) * 0.05:.1f}"])      # high in the middle of the body, low at its edge
    shade = grey(lum, w, h, ["-blur", f"0x{max(w, h) * 0.012:.1f}"])

    xs, ys = [i % w for i in inside], [i // w for i in inside]
    x0, x1, y0, y1 = min(xs), max(xs) + 1, min(ys), max(ys) + 1
    k = min(0.92 * ASPECT / (x1 - x0), 0.94 / (y1 - y0))      # figure heights in a pixel: as large as fits, standing on the lower edge
    ox, oy = 0.5 - (x0 + x1) / 2 * k / ASPECT, 0.995 - y1 * k
    cx, cy = sum(xs) / len(xs), sum(ys) / len(ys)
    reach = max(((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 for x, y in zip(xs, ys)) or 1
    light, bright, dark = [0.0] * n, [0.0] * n, [0.0] * n
    for i in range(n):
        m = mask[i] / 255
        if m < 0.02: continue
        v = 0.45 + 0.5 * soft[i] / 255 if flat else clamp((lum[i] - lo) / max(1, hi - lo))
        bright[i] = v * (0.35 + 0.65 * m)
        light[i] = m * (v ** 0.9) if v > 0.05 else 0.0
        dark[i] = m * m * (0.25 + (1 - v)) if how != "whole" else m ** 3 * (1 - v)

    total, first, rnd = WIDE * HIGH // 2, DARK * BLOCK, random.Random(zlib.crc32(px))
    pick = lambda weights, count: rnd.choices(range(n), cum_weights=list(itertools.accumulate(weights)), k=count)
    if not any(light): raise Refused("That picture is too dark")
    out, thumb, r = bytearray(WIDE * HIGH * 3), bytearray(500 * 300), rnd.random
    behind = pick(dark, first) if any(dark) else pick(light, first)
    for q, i in enumerate(itertools.chain(behind, pick(light, total - first))):
        x, y = i % w, i // w
        gx, gy = clamp(ox + (x + r()) * k / ASPECT), clamp(oy + (y + r()) * k)
        a, b = int(gx * 4095 + 0.5), int(gy * 4095 + 0.5)
        far = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / reach
        bend = 0 if how == "whole" else int(150 * ss(0.55, 1.0, far) * (1 - ss(0.45, 0.85, soft[i] / 255)) * (1 - ss(0.80, 0.94, gy)))
        depth = 75 + int(145 * clamp(0.62 * soft[i] / 255 + 0.38 * shade[i] / 255))
        o = q * 6
        out[o], out[o + 1], out[o + 2] = a >> 4, b >> 4, (a & 15) << 4 | (b & 15)
        out[o + 3] = 0 if q < first else 2 + int(clamp(bright[i] * (0.92 + 0.16 * r())) * 83 + 0.5)
        out[o + 4], out[o + 5] = bend, depth
        if q >= first:
            t = min(299, int(gy * 300)) * 500 + min(499, int(gx * 500)); v = int(255 * bright[i] ** 1.3)
            if v > thumb[t]: thumb[t] = v
    return out, thumb, how

def png(w, h, colour, raw):
    step = w * (3 if colour == 2 else 1)
    chunk = lambda t, b: struct.pack(">I", len(b)) + t + b + struct.pack(">I", zlib.crc32(t + b))
    rows = b"".join(b"\0" + bytes(raw[y * step:(y + 1) * step]) for y in range(h))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, colour, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b"")

def put(path, data):
    part = path.with_name(path.name + ".part")
    part.write_bytes(data); os.replace(part, path)
def read(path):
    try: j = json.loads(path.read_text("utf-8"))
    except (OSError, ValueError): return {}
    return j if isinstance(j, dict) else {}

def made():
    found = []
    for p in DIR.glob("*.json"):
        if ID.fullmatch(p.stem) and p.with_suffix(".png").is_file(): found.append((p.stat().st_ctime if not read(p).get("made") else read(p)["made"], p.stem, read(p)))
    return sorted(found, key=lambda f: (f[0], f[1]))
def report(**more):
    figs = [{"id": "original", "name": "", "thumb": "", "eyes": [], "own": False}] if ORIGINAL.is_file() else []
    figs += [{"id": i, "name": str(j.get("name") or i), "thumb": str(DIR / (i + ".thumb.png")), "eyes": j.get("eyes") or [], "own": True} for _, i, j in made()]
    worn = str(read(WORN).get("id") or "original") if WORN.is_file() else ""
    return {"ok": True, "worn": worn, "figures": figs, **more}
def known(i):
    if not ID.fullmatch(i) or not (DIR / (i + ".json")).is_file(): raise Refused("No such figure")
    return i
def wear(i):
    if i == "original":
        if not ORIGINAL.is_file(): raise Refused("The Sleeper's own picture is not installed")
        put(WORN, b'{"id": "original"}\n')
    else: put(WORN, (json.dumps({"id": known(i), "eyes": read(DIR / (i + ".json")).get("eyes") or []}) + "\n").encode())

def drop(i):
    for end in (".json", ".png", ".thumb.png"): (DIR / (i + end)).unlink(missing_ok=True)

def main(argv):
    cmd, rest = (argv[0] if argv else ""), argv[1:]
    if cmd == "list" and not rest: return report()
    if cmd not in ("make", "eyes", "remove") or not rest: raise Refused("usage: sleeper-figure.py list | make <picture> [name] | eyes <id> [x1 y1 x2 y2] | remove <id>")
    os.umask(0o077); DIR.mkdir(parents=True, exist_ok=True)
    with open(DIR / ".lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if cmd == "make":
            src = pathlib.Path(rest[0]).expanduser().resolve()
            if not src.is_file(): raise Refused("No such picture")
            if src.stat().st_size > 60 * 1024 * 1024: raise Refused("That picture is too large: use one under 60 MB")
            name = re.sub(r"[\x00-\x1f\x7f]", "", rest[1] if len(rest) > 1 else src.stem).strip()[:40] or "Figure"
            out, thumb, how = grains(str(src))
            i = (re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:32] or "figure") + "-" + os.urandom(3).hex()
            put(DIR / (i + ".png"), png(WIDE, HIGH, 2, out)); put(DIR / (i + ".thumb.png"), png(500, 300, 0, thumb))
            put(DIR / (i + ".json"), (json.dumps({"name": name, "made": time.time(), "eyes": [], "how": how}) + "\n").encode())
            wear(i)
            for _, old, _ in made():                          # one at a time: the one before goes
                if old != i: drop(old)
            return report(made=i, how=how)
        i = rest[0]
        doc = read(DIR / (known(i) + ".json")); worn = read(WORN).get("id") == i
        if cmd == "eyes":
            try: v = [round(float(s), 4) for s in rest[1:]]
            except ValueError: raise Refused("Eyes are four numbers from 0 to 1")
            if len(v) not in (0, 4) or not all(0 <= s <= 1 for s in v): raise Refused("Eyes are four numbers from 0 to 1")
            doc["eyes"] = sorted([v[:2], v[2:]]) if v else []
            put(DIR / (i + ".json"), (json.dumps(doc) + "\n").encode())
            if worn: wear(i)
        else:
            if worn:
                if ORIGINAL.is_file(): wear("original")
                else: WORN.unlink(missing_ok=True)
            drop(i)
        return report()

if __name__ == "__main__":
    try: print(json.dumps(main(sys.argv[1:])))
    except Refused as e: print(json.dumps({"ok": False, "error": str(e)})); sys.exit(1)
    except OSError as e: print(json.dumps({"ok": False, "error": "Could not save the figure: " + (e.strerror or "disk error")})); sys.exit(1)
