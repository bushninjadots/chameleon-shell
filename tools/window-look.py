#!/usr/bin/env python3
"""Chameleon · tools/window-look.py <x,y wxh> [<x,y wxh>…]: the colours one window is made of, for the screen frame that matches it
(services/WindowMatch.qml). Prints one line of JSON: { paper, ink, accent, light, busy }.

  paper   the commonest colour along the window's rim, where the frame meets it
  ink     the commonest calm colour that is easy to read on the paper
  accent  the most colourful one there is enough of
  busy    the rim has no colour of its own (a film, a photo): nothing can continue it

The rectangles after the first are left out: our own widgets lie there.
grim's picture comes through a pipe: it is never written anywhere and is gone when this ends."""
import json
import re
import subprocess
import sys
from collections import Counter

STEP = 3            # every third pixel, both ways: plenty for a palette
RIM = 24            # px of the window's edge that count as its rim


def read_ppm(data):
    head = re.match(rb"P6\s+(\d+)\s+(\d+)\s+255\s", data)
    if not head:
        raise ValueError("not a picture")
    w, h = int(head[1]), int(head[2])
    if len(data) - head.end() < w * h * 3:
        raise ValueError("cut short")
    return w, h, memoryview(data)[head.end():]


def lum(c):
    r, g, b = (v / 255 / 12.92 if v <= 10 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    hi, lo = max(lum(a), lum(b)), min(lum(a), lum(b))
    return (hi + 0.05) / (lo + 0.05)


def colourful(c):
    """0 grey .. 1 pure; a dark or pale colour counts for less than its hue alone would"""
    return (max(c) - min(c)) / 255


def bins(counts):
    out = {}
    for c, n in counts.items():
        k = (c[0] >> 4, c[1] >> 4, c[2] >> 4)
        at = out.setdefault(k, [0, c, 0])
        at[0] += n
        if n > at[2]:
            at[1], at[2] = c, n
    return sorted(((n, c) for n, c, _ in out.values()), reverse=True)


def look(w, h, px, out=()):
    rows, rim = Counter(), Counter()
    for y in range(0, h, STEP):
        row = bytes(px[y * w * 3:(y + 1) * w * 3])
        line = list(zip(row[0::3 * STEP], row[1::3 * STEP], row[2::3 * STEP]))
        for x0, y0, x1, y1 in out:
            if y0 <= y < y1:
                line[max(0, (x0 + STEP - 1) // STEP):max(0, (x1 + STEP - 1) // STEP)] = [None] * len(line[max(0, (x0 + STEP - 1) // STEP):max(0, (x1 + STEP - 1) // STEP)])
        rows.update(line)
        if y < RIM or y >= h - RIM:
            rim.update(line)
        else:
            k = max(1, RIM // STEP)
            rim.update(line[:k])
            rim.update(line[-k:])
    rows.pop(None, None)
    if len(rim) == 1 and None in rim:
        rim = Counter(rows)
    rim.pop(None, None)
    around, every = bins(rim), bins(rows)
    paper, total = around[0][1], sum(rows.values())
    # neighbours of the paper are the paper too: a tint, a soft shadow, a half see-through terminal
    near = sum(n for n, c in around if max(abs(a - b) for a, b in zip(c, paper)) <= 20)
    light = lum(paper) > 0.35
    # what is written most, the strong writing before the faint
    words = [(n * contrast(c, paper) ** 2, c) for n, c in every if n > total * 0.0004 and contrast(c, paper) >= 5 and colourful(c) < 0.3]
    ink = max(words)[1] if words else ((26, 24, 22) if light else (240, 240, 238))
    best, accent = 0.0, ink
    for n, c in every:
        if n < total * 0.0005 or contrast(c, paper) < 2.2:
            continue
        score = colourful(c) * min(1.0, n / total / 0.004) ** 0.35
        if score > best:
            best, accent = score, c
    if best < 0.12:
        accent = ink
    code = lambda c: "#%02x%02x%02x" % c
    return {"paper": code(paper), "ink": code(ink), "accent": code(accent), "light": light, "busy": near < sum(rim.values()) * 0.5}


def main():
    if len(sys.argv) < 2 or not all(re.fullmatch(r"-?\d+,-?\d+ [1-9]\d*x[1-9]\d*", a) for a in sys.argv[1:]):
        print("usage: window-look.py <x,y wxh> [<x,y wxh>…]", file=sys.stderr)
        return 64
    shot = subprocess.run(["grim", "-t", "ppm", "-g", sys.argv[1], "-"], stdout=subprocess.PIPE, timeout=5, check=False)
    if shot.returncode != 0:
        return 1
    (left, top, wide, _), *mine = [[int(v) for v in re.split("[, x]", a)] for a in sys.argv[1:]]
    w, h, px = read_ppm(shot.stdout)
    k = w / wide        # a scaled display has more pixels than its layout says
    out = [[round((v - o) * k) for v, o in ((x, left), (y, top), (x + rw, left), (y + rh, top))] for x, y, rw, rh in mine]
    print(json.dumps(look(w, h, px, out)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
