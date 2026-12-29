#!/usr/bin/env python3
"""make-sounds.py — draws lock/sounds/lock.wav and unlock.wav: two soft bell notes, down for lock and up for unlock."""
import array
import math
from pathlib import Path
import wave

RATE = 48000
OUT = Path(__file__).resolve().parent.parent / "lock/sounds"
NOTES = {"lock": (659.26, 440.0), "unlock": (440.0, 659.26)}      # E5 and A4


def note(f, t):
    if t < 0:
        return 0.0
    swell = min(1.0, t / 0.006)
    return swell * sum(a * math.sin(2 * math.pi * f * h * t) * math.exp(-t * d) for h, a, d in ((1, 1.0, 11), (2, 0.28, 18), (3.01, 0.09, 30)))


OUT.mkdir(parents=True, exist_ok=True)
for name, (first, second) in NOTES.items():
    n = int(RATE * 0.55)
    s = [(note(first, i / RATE) + note(second, i / RATE - 0.09)) * min(1.0, (n - i) / (RATE * 0.05)) for i in range(n)]
    top = max(map(abs, s))
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setparams((1, 2, RATE, 0, "NONE", ""))
        w.writeframes(array.array("h", (int(v / top * 0.6 * 32767) for v in s)).tobytes())
