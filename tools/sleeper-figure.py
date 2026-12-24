#!/usr/bin/env python3
# Chameleon · tools/sleeper-figure.py — turns a picture into a figure of ash (lock/SleeperFigure.qml), in place of the one before.
#   sleeper-figure.py list                        the figures there are, and which one is worn
#   sleeper-figure.py make <picture> [name] [--cut auto|whole] [--look natural|bright|outline]
#                                                 build one from a PNG, JPEG, WebP, BMP or GIF, and wear it
#   sleeper-figure.py again <id> [--cut …] [--look …]   the same picture, made another way
#   sleeper-figure.py eyes <id> [x1 y1 x2 y2]     where its eyes glow, 0..1 across the figure; none given: no eyes
#   sleeper-figure.py remove <id>                 delete it; the Sleeper himself (tools/sleeper-install.sh) comes back, if he is installed
# One JSON line on stdout: {"ok":true,"worn":id,"figures":[{id,name,thumb,eyes}]} or {"ok":false,"error":…}. Everything stays in
# $XDG_DATA_HOME/chameleon: figures/<id>.png (the grains), .json, .thumb.png; sleeper-figure.png.ok says which one is worn.
# Needs ImageMagick; tools/subject-helper.sh adds the part that finds the subject of a busy photo. The grains: two pixels each, as sleeper-grains.vert reads them.
import bisect, collections, fcntl, itertools, json, math, os, pathlib, random, re, shutil, struct, subprocess, sys, time, zlib

DATA = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share") / "chameleon"
DIR, ORIGINAL, WORN = DATA / "figures", DATA / "sleeper-figure.png", DATA / "sleeper-figure.png.ok"
ID = re.compile(r"[a-z0-9][a-z0-9-]{0,47}")
HELPER, TOOLS = DATA / "subject", pathlib.Path(__file__).resolve().parent
WIDE, HIGH, BLOCK, DARK = 1024, 893, 16000, 9                 # the file; grains in a draw; draws of the dark behind him
ASPECT = 1200 / 720                                          # Sleeper.js
LOOK = 640                                                   # px: the picture is read at this size
CUTS, LOOKS = ("auto", "whole"), ("natural", "bright", "outline")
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

# what belongs to the subject, 0..255 per pixel: its own transparency, else everything the plain background doesn't reach, else what
# the helper finds, else the whole picture with soft edges
def subject(w, h, d, px, cut):
    n = w * h
    if cut != "whole":
        if d == 4:
            a = px[3::4]
            if n * 0.03 < sum(1 for v in a if v < 128) < n * 0.998: return bytearray(a), "cutout"
        m, sure = plain(w, h, d, px)
        if m and sure: return faded(m, w, h), "plain"
        f = found(w, h, d, px)
        if f: return faded(f, w, h), "found"
        if m: return faded(m, w, h), "plain"
    m = bytearray(n)
    for y in range(h):
        v = abs(2 * (y + 0.5) / h - 1) ** 3
        for x in range(w): m[y * w + x] = int(255 * (1 - ss(0.45, 0.95, abs(2 * (x + 0.5) / w - 1) ** 3 + v)))
    return m, "whole"

# a subject the picture cuts off at the top or a side ends in a ragged fade there, not in a straight line; below, the ash hides it
def faded(m, w, h):
    band = max(4, int(min(w, h) * 0.09))
    wave = lambda t: 0.55 + 0.25 * math.sin(t * 0.045 + 1.0) + 0.20 * math.sin(t * 0.13)
    for y in range(h):
        for x in (range(w) if y < band else itertools.chain(range(band), range(w - band, w))):
            i = y * w + x
            if m[i]: m[i] = int(m[i] * ss(0, band * wave(x), y + 0.5) * ss(0, band * wave(y), x + 0.5) * ss(0, band * wave(y + 50), w - x - 0.5))
    return m

# flood in from the border through whatever changes slowly (a sky may run from dark to light). The outline it stops at must be a real
# one: a cut through the middle of a soft area means the background was not plain after all. → mask or None, and whether it is certain
def plain(w, h, d, px):
    n = w * h
    R, G, B = px[0::d], px[1::d], px[2::d]
    rim = list(range(w)) + [y * w + w - 1 for y in range(1, h)] + list(range(n - 2, n - w - 1, -1)) + [y * w for y in range(h - 2, 0, -1)]      # once around
    mid = [sorted(c[i] for i in rim)[len(rim) // 2] for c in (R, G, B)]
    far = lambda i: max(abs(R[i] - mid[0]), abs(G[i] - mid[1]), abs(B[i] - mid[2]))
    runs, last = [[]], rim[-1]                                # stretches of the border without a jump: a sky may be dark above and light below
    for i in rim:
        if max(abs(R[i] - R[last]), abs(G[i] - G[last]), abs(B[i] - B[last])) > 12: runs.append([])
        runs[-1].append(i); last = i
    if len(runs) > 1 and max(abs(c[rim[0]] - c[rim[-1]]) for c in (R, G, B)) <= 12: runs[0] = runs.pop() + runs[0]
    main = set(max(runs, key=len))
    if len(main) < 0.5 * len(rim): main = set()
    seen, todo = bytearray(n), collections.deque()
    for i in rim:
        if i in main or far(i) < 40: seen[i] = 1; todo.append((i, float(R[i]), float(G[i]), float(B[i])))
    even = len(todo) / len(rim)
    if even < 0.55: return None, False
    while todo:
        i, a, b, c = todo.popleft(); x = i % w
        for j in (i - 1 if x else -1, i + 1 if x < w - 1 else -1, i - w, i + w):
            if 0 <= j < n and not seen[j]:
                p, q, r = R[j], G[j], B[j]
                if max(abs(p - a), abs(q - b), abs(r - c)) < 24 and max(abs(R[i] - p), abs(G[i] - q), abs(B[i] - r)) < 13:
                    seen[j] = 1; todo.append((j, a + (p - a) * 0.06, b + (q - b) * 0.06, c + (r - c) * 0.06))
    if not 0.05 < sum(seen) / n < 0.9985: return None, False
    m = whole_parts(seen, w, h)
    edge = soft = 0
    for i in range(n - w):
        for j in (i + 1, i + w):
            if m[i] != m[j] and (j == i + w or j % w):
                k = 2 if j == i + 1 else 2 * w                # two pixels either way: the edge itself may be blurred
                p, q = max(0, i - k), min(n - 1, j + k)
                edge += 1; soft += max(abs(R[p] - R[q]), abs(G[p] - G[q]), abs(B[p] - B[q])) < 26
    if not edge or soft / edge > 0.30: return None, False
    if sum(mid) > 330: m = bytearray(grey(m, w, h, ["-morphology", "Erode", "Disk:3.5"]))      # a light background leaves a bright line around the subject
    return m, even > 0.9 and soft / edge < 0.12

# the helper, if it is installed (tools/subject-helper.sh)
def found(w, h, d, px):
    model = HELPER / "u2netp.onnx"
    if not model.is_file(): return None
    small = magick(["-size", f"{w}x{h}", "-depth", "8", "rgb:-", "-resize", "320x320!", "-depth", "8", "rgb:-"], bytes(v for i in range(0, w * h * d, d) for v in px[i:i + 3]))
    for python in (HELPER / "venv/bin/python", sys.executable):
        try: r = subprocess.run([str(python), str(TOOLS / "find-subject.py"), str(model)], input=small, capture_output=True, timeout=60)
        except (OSError, subprocess.TimeoutExpired): continue
        if r.returncode == 0 and len(r.stdout) == 320 * 320: break
    else: return None
    if not 0.006 < sum(1 for v in r.stdout if v > 127) / len(r.stdout) < 0.97: return None
    m = bytearray(grey(r.stdout, 320, 320, ["-filter", "Mitchell", "-resize", f"{w}x{h}!", "-level", "28%,72%"]))
    keep = whole_parts(bytearray(1 if v < 128 else 0 for v in m), w, h)
    near = grey(keep, w, h, ["-morphology", "Dilate", "Disk:4"])
    return bytearray(v if near[i] > 127 else 0 for i, v in enumerate(m))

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

# spread `count` places over the pixels by weight as evenly as they go: chance alone leaves holes in bright parts and clots beside them.
# Every block is even by itself, because a small figure draws only the first of them
def spread(weights, w, count, rnd):
    order = sorted((i for i, v in enumerate(weights) if v > 0), key=lambda i: woven(i % w, i // w))
    sums = list(itertools.accumulate(weights[i] for i in order))
    places = []
    for b in range(-(-count // BLOCK)):
        size = min(BLOCK, count - b * BLOCK)
        step, at = sums[-1] / size, b * 0.61803399 % 1
        part = [order[min(len(order) - 1, bisect.bisect_right(sums, (k + (at + 0.4 * rnd.random()) % 1) * step))] for k in range(size)]      # a little loose: exact steps weave a pattern
        rnd.shuffle(part); places += part
    return places
TWICE = [sum((v >> b & 1) << 2 * b for b in range(10)) for v in range(1024)]
def woven(x, y): return TWICE[x] | TWICE[y] << 1                # neighbours in the picture stay neighbours in the row

# the strong lines, 0..1 per pixel, read from a smoothed picture so the noise of the camera draws none
def contours(lum, w, h, inside):
    s, g = grey(lum, w, h, ["-blur", f"0x{max(w, h) * 0.0032:.2f}"]), [0.0] * (w * h)
    for i in inside:
        x = i % w
        if 0 < x < w - 1 and w <= i < w * h - w:
            a, b, c, d, e, f, k, l = s[i - w - 1], s[i - w], s[i - w + 1], s[i - 1], s[i + 1], s[i + w - 1], s[i + w], s[i + w + 1]
            g[i] = math.hypot(c + 2 * e + l - a - 2 * d - f, f + 2 * k + l - a - 2 * b - c)
    top = max(60.0, sorted(g[i] for i in inside)[int(len(inside) * 0.965)])
    return [ss(0.22, 1.0, v / top) if v else 0.0 for v in g]

def grains(path, cut="auto", style="natural"):
    src = f"{kind(path)}:{path}[0]"
    w, h, d, px = look(src)
    if min(w, h) < 48: raise Refused("That picture is too small: use one of at least 48 pixels")
    mask, how = subject(w, h, d, px, cut)
    box = [i for i in range(w * h) if mask[i] > 127]
    if box and how != "whole":                                # a small subject in a large picture: read that part again, closer
        l, r, t, b = min(i % w for i in box), max(i % w for i in box) + 1, box[0] // w, box[-1] // w + 1
        if max((r - l) / w, (b - t) / h) < 0.6:
            W, H = (int(v) for v in magick([src, "-auto-orient", "-format", "%w %h", "info:-"]).split()[:2])
            f, m = W / w, max(r - l, b - t) * 0.12 + 2
            x0, y0, x1, y1 = max(0, l - m), max(0, t - m), min(w, r + m), min(h, b + m)
            near = look(src, f"{int((x1 - x0) * f)}x{int((y1 - y0) * f)}+{int(x0 * f)}+{int(y0 * f)}")
            if min(near[:2]) >= 24:
                closer, how2 = subject(*near, cut)
                if how2 == how: (w, h, d, px), mask = near, closer
    n = w * h
    inside = [i for i in range(n) if mask[i] > 127]
    if len(inside) < max(60, n * 0.004): raise Refused("No clear subject found: use a picture with a plain or see-through background")
    # as bright as it looks, with strong colours counting for more: the grains have no red of their own to show
    lum = bytes((px[i * d] * 32 + px[i * d + 1] * 110 + px[i * d + 2] * 12 + max(px[i * d], px[i * d + 1], px[i * d + 2]) * 102) >> 8 for i in range(n))
    order = sorted(lum[i] for i in inside)
    lo, hi = order[int(len(order) * 0.03)], order[int(len(order) * 0.98)]
    flat, plainly = hi - lo < 26, lum
    if not flat:                                              # bring the small shapes out, then use the whole range
        fill = order[len(order) // 2]
        lum = grey(bytes(lum[i] if mask[i] > 127 else fill for i in range(n)), w, h, ["-clahe", "25x25%+128+2.2"])
        order = sorted(lum[i] for i in inside); lo, hi = order[int(len(order) * 0.03)], order[int(len(order) * 0.985)]
    soft = grey(mask, w, h, ["-virtual-pixel", "black", "-blur", f"0x{max(w, h) * 0.05:.1f}"])      # high in the middle of the body, low at its edge
    # its lines, and a thin light along its outline: they carry a dark subject, which would be nothing but a hole in the ash
    lines = [0.0] * n if flat else contours(plainly, w, h, inside)
    inner = grey(mask, w, h, ["-virtual-pixel", "white", "-blur", f"0x{max(w, h) * 0.008:.1f}"]) if how != "whole" else b"\xff" * n
    middle = clamp((order[len(order) // 2] - lo) / max(1, hi - lo), 0.02, 0.98)
    lift = clamp(math.log({"bright": 0.62}.get(style, 0.42)) / math.log(middle), 0.45, 1.25)       # towards an even middle, not all the way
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
        if not flat:
            line, rim = lines[i], clamp((1 - inner[i] / 255) * 2) * m
            v = max(0.14 * v ** lift, line, 0.85 * rim) if style == "outline" else clamp(v ** lift + 0.45 * line * (1 - v) + 0.40 * rim * (1 - v))
        bright[i] = v * (0.35 + 0.65 * m)
        light[i] = m * (0.10 + v ** 0.8) if v > 0.04 else 0.0
        dark[i] = m * m * (0.25 + (1 - v)) if how != "whole" else m ** 3 * (1 - v)

    total, first, rnd = WIDE * HIGH // 2, DARK * BLOCK, random.Random(zlib.crc32(px))
    if not any(light): raise Refused("That picture is too dark")
    out, thumb, r = bytearray(WIDE * HIGH * 3), bytearray(500 * 300), rnd.random
    behind = spread(dark if any(dark) else light, w, first, rnd)
    for q, i in enumerate(itertools.chain(behind, spread(light, w, total - first, rnd))):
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
    figs += [{"id": i, "name": str(j.get("name") or i), "thumb": str(DIR / (i + ".thumb.png")), "eyes": j.get("eyes") or [], "own": True, "how": str(j.get("how") or ""), "cut": j.get("cut") if j.get("cut") in CUTS else "auto", "look": j.get("look") if j.get("look") in LOOKS else "natural",
              "again": pathlib.Path(str(j.get("source") or "/")).is_file()} for _, i, j in made()]
    worn = str(read(WORN).get("id") or "original") if WORN.is_file() else ""
    return {"ok": True, "worn": worn, "figures": figs, "helper": (HELPER / "u2netp.onnx").is_file(), **more}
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

def options(args):
    left, got, args = [], {}, list(args)
    while args:
        a = args.pop(0)
        if a not in ("--cut", "--look"): left.append(a); continue
        if not args or args[0] not in (CUTS if a == "--cut" else LOOKS): raise Refused("--cut is auto or whole; --look is natural, bright or outline")
        got[a[2:]] = args.pop(0)
    return left, got

def main(argv):
    cmd, (rest, how) = (argv[0] if argv else ""), options(argv[1:])
    if cmd == "list" and not rest: return report()
    if cmd not in ("make", "again", "eyes", "remove") or not rest: raise Refused("usage: sleeper-figure.py list | make <picture> [name] | again <id> | eyes <id> [x1 y1 x2 y2] | remove <id>")
    os.umask(0o077); DIR.mkdir(parents=True, exist_ok=True)
    with open(DIR / ".lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if cmd in ("make", "again"):
            before = read(DIR / (known(rest[0]) + ".json")) if cmd == "again" else {}
            src = pathlib.Path(str(before.get("source") or "/") if before else rest[0]).expanduser().resolve()
            if not src.is_file(): raise Refused("The picture it was made from is not there any more" if before else "No such picture")
            if src.stat().st_size > 60 * 1024 * 1024: raise Refused("That picture is too large: use one under 60 MB")
            name = before.get("name") or re.sub(r"[\x00-\x1f\x7f]", "", rest[1] if len(rest) > 1 else src.stem).strip()[:40] or "Figure"
            cut, style = how.get("cut") or before.get("cut") or "auto", how.get("look") or before.get("look") or "natural"
            out, thumb, way = grains(str(src), cut, style)
            i = (re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:32] or "figure") + "-" + os.urandom(3).hex()
            eyes = before.get("eyes") or [] if before.get("how") == way else []       # another cut puts it in another place
            put(DIR / (i + ".png"), png(WIDE, HIGH, 2, out)); put(DIR / (i + ".thumb.png"), png(500, 300, 0, thumb))
            put(DIR / (i + ".json"), (json.dumps({"name": name, "made": time.time(), "eyes": eyes, "how": way, "source": str(src), "cut": cut, "look": style}) + "\n").encode())
            wear(i)
            for _, old, _ in made():                          # one at a time: the one before goes
                if old != i: drop(old)
            return report(made=i, how=way)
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
