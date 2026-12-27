#!/usr/bin/env python3
"""ink-letters.py <picture.ppm> [x y w h] [width] — where letters and digits are on a picture of the screen, for the Inkform
launcher: what is typed there is written with letters lifted off the screen. x y w h (0..1) is the part to look in, width the
screen's own width when the picture has more pixels. Prints {"a": [[x, y, w, h, paper], …], …} in pixels of the picture; paper
is the colour it is written on, 0xrrggbb.
No text recognition and nothing to install: it compares the shape of every small mark with the ones in ink-letters.json, and
leaves out whatever it is not sure of. It knows letters, never words, and keeps nothing."""
import json
import os
import re
import sys
import time
from bisect import bisect_left
from collections import Counter

PERF = os.environ.get("CHAMELEON_PERF") == "1"

GRID_W, GRID_H = 9, 12              # a shape is this many cells, one bit each
TILE_W, TILE_H = 192, 48            # each has one paper colour
CONTRAST = 62


def shape(runs, x0, y0, w, h):
    """runs (y, x0, x1) of one mark as bits, set where it covers most of a cell"""
    cover = [0.0] * (GRID_W * GRID_H)
    sx, sy = GRID_W / w, GRID_H / h
    for y, a, b in runs:
        top, left, right = (y - y0) * sy, (a - x0) * sx, (b - x0) * sx
        end = top + sy
        for r in range(int(top), min(GRID_H, int(end - 1e-6) + 1)):
            v = min(end, r + 1) - max(top, r)
            for c in range(int(left), min(GRID_W, int(right - 1e-6) + 1)):
                cover[r * GRID_W + c] += v * (min(right, c + 1) - max(left, c))
    return sum(1 << i for i, v in enumerate(cover) if v > 0.45)


def marks(px, w, h):
    """connected marks that differ from the paper around them, [runs, x0, y0, x1, y1], and the paper of every tile"""
    green, before, parent, paper_of, runs = px[1::3], [], [], {}, []

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    ink = re.compile(b"\x01+")
    for ty in range(0, h, TILE_H):
        rows, tables = range(ty, min(h, ty + TILE_H)), []
        for tx in range(0, w, TILE_W):
            wide = min(TILE_W, w - tx)
            block = b"".join(green[y * w + tx:y * w + tx + wide] for y in rows[::4])
            counts = Counter(block)
            paper = counts.most_common(1)[0][0]
            at = block.index(paper)
            at = 3 * ((ty + 4 * (at // wide)) * w + tx + at % wide)
            paper_of[ty // TILE_H, tx // TILE_W] = int.from_bytes(px[at:at + 3], "big")
            # most of a tile with writing is paper; anything else is a picture
            near = sum(counts.get(v, 0) for v in range(max(0, paper - 6), min(256, paper + 7)))
            tables.append(bytes(abs(v - paper) > CONTRAST for v in range(256)) if near > 0.45 * len(block) else bytes(256))
        for y in rows:
            line = b"".join(green[y * w + tx:y * w + min(w, tx + TILE_W)].translate(tables[i]) for i, tx in enumerate(range(0, w, TILE_W)))
            now, j = [], 0
            for m in ink.finditer(line):
                (a, b), me = m.span(), -1
                while j < len(before) and before[j][1] < a:
                    j += 1
                k = j
                while k < len(before) and before[k][0] <= b:
                    root = find(before[k][2])
                    if me < 0:
                        me = root
                    elif root != me:
                        parent[root] = me
                    k += 1
                if me < 0:
                    me = len(parent)
                    parent.append(me)
                now.append((a, b, me))
                runs.append((y, a, b, me))
            before = now
    out = {}
    for y, a, b, i in runs:
        c = out.setdefault(find(i), [[], a, y, b, y + 1])
        c[0].append((y, a, b))
        c[1], c[3], c[4] = min(c[1], a), max(c[3], b), y + 1
    return list(out.values()), paper_of


class Shapes:
    """the known letters; most marks on a page are one of a few dozen shapes, so every answer is kept"""

    def __init__(self, path):
        with open(path) as f:
            self.all = sorted((int(a) / 1000, int(n, 16), c) for c, v in json.load(f).items() for a, n in (t.split(":") for t in v.split()))
        self.aspects, self.known = [t[0] for t in self.all], {}

    def name(self, bits, w, h):
        key = bits, w, h
        if key not in self.known:
            self.known[key] = self.look(bits, w / h, h)
        return self.known[key]

    def look(self, bits, aspect, h):
        best = {}                   # how far it is from each letter, upper and lower case as one
        for a, n, c in self.all[bisect_left(self.aspects, aspect - 0.22):bisect_left(self.aspects, aspect + 0.22)]:
            d, k = (bits ^ n).bit_count() + 30 * abs(aspect - a), c.lower()
            if k not in best or d < best[k][0]:
                best[k] = d, c
        order = sorted(best.values()) + [(99, "")]
        if not best:
            return None
        far, ahead = order[0][0], order[1][0] - order[0][0]
        small = h <= 7              # few pixels: easier to mistake
        sure = far <= (12 if small else 14) and ahead >= (3.5 if small else 2.5) or far <= 22 and ahead >= (5.5 if small else 5)
        return (order[0][1], far) if sure else None


def letters(px, w, h, shapes):
    found, paper_of = marks(px, w, h)
    found = [m for m in found if m[4] - m[2] <= 60 and m[3] - m[1] <= 70]
    dots, out = {}, []
    for m in found:
        if m[4] - m[2] < 5 and m[3] - m[1] < 8:
            dots.setdefault((m[1] // 16, m[4] // 16), []).append(m)
    for runs, x0, y0, x1, y1 in found:
        tall = y1 - y0
        if tall < 5:
            continue
        near = [d for gx in {x0 // 16, x1 // 16} for gy in {(y0 - max(3, tall // 2)) // 16, y0 // 16} for d in dots.get((gx, gy), ())]
        for d in near:              # the dot of an i or a j
            if d[4] <= y0 and y0 - d[4] <= max(3, tall * 0.45) and d[1] >= x0 - 2 and d[3] <= x1 + 2 and y0 - d[2] < tall * 0.6 + 2:
                runs, y0 = d[0] + runs, d[2]
                break
        wide, tall = x1 - x0, y1 - y0
        name = shapes.name(shape(runs, x0, y0, wide, tall), wide, tall) if tall >= 6 else None
        if name:
            out.append((name[1], name[0], x0, y0, wide, tall, paper_of[y0 // TILE_H, x0 // TILE_W]))
    return sorted(out)


def picture(path, part, width):
    """a part of a P6 picture: pixels, size, where it starts, and how many pixels of the picture one of them stands for"""
    with open(path, "rb") as f:
        b = f.read()
    head = re.match(rb"P6\s+(\d+)\s+(\d+)\s+255\s", b)
    w, h, b = int(head[1]), int(head[2]), memoryview(b)[head.end():]
    step = max(1, int(w / width + 0.01)) if width > 0 else 1
    x0, y0 = max(0, int(part[0] * w)), max(0, int(part[1] * h))
    x1, y1 = min(w, int((part[0] + part[2]) * w)), min(h, int((part[1] + part[3]) * h))
    wide = (x1 - x0) // step
    rows = [bytes(b[3 * (y * w + x0):3 * (y * w + x0 + wide * step)]) for y in range(y0, y1, step)]
    if step > 1:
        def thin(row):
            out = bytearray(3 * wide)
            for c in range(3):
                out[c::3] = row[c::3 * step]
            return bytes(out)
        rows = [thin(r) for r in rows]
    return b"".join(rows), wide, len(rows), x0, y0, step


def main():
    t0 = time.perf_counter() if PERF else 0.0
    n = [float(a) for a in sys.argv[2:]]
    px, w, h, x0, y0, step = picture(sys.argv[1], n[:4] if len(n) >= 4 else (0, 0, 1, 1), n[4] if len(n) > 4 else 0)
    out = {}
    if w > 0 and h > 0:
        shapes = Shapes(os.path.join(os.path.dirname(os.path.abspath(__file__)), "ink-letters.json"))
        for _, c, x, y, lw, lh, paper in letters(px, w, h, shapes):
            out.setdefault(c, []).append([x0 + x * step, y0 + y * step, lw * step, lh * step, paper])
    print(json.dumps({c: v[:80] for c, v in out.items()}, separators=(",", ":")))
    if PERF:
        print(f"[perf] ink-letters {w}x{h} step={step}: {(time.perf_counter() - t0) * 1000:.1f} ms", file=sys.stderr)


if __name__ == "__main__":
    main()
