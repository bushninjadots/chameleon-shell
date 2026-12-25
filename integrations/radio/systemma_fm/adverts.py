"""Reads adverts.txt, and produces an advert: voices, a tune behind them, sound effects, and the small print.
Every note and noise is drawn with sums here. Nothing is sampled."""
import os, random, re, zlib

CAST = {'boom': ('am_onyx', .92), 'hype': ('am_puck', 1.16), 'sales': ('am_adam', 1.12), 'dad': ('am_michael', 1.02), 'lad': ('am_liam', 1.06), 'cool': ('am_echo', .94), 'gran': ('bf_emma', .92), 'mum': ('af_sarah', 1.05),
        'sweet': ('af_heart', .95), 'nova': ('af_nova', 1.1), 'sky': ('af_sky', 1.04), 'whisper': ('af_nicole', .9), 'lord': ('bm_lewis', .98), 'toff': ('bm_fable', 1.0), 'lady': ('bf_alice', 1.0), 'lily': ('bf_lily', 1.0), 'emma': ('bf_emma', 1.04), 'small': ('am_eric', 1.5)}
SOUNDS = 'till ding boom glass crowd rev siren boing horn eagle error sizzle phone thunder scratch cork'.split()
MUSIC = 'rock sunny pharma luxury action march kids lounge country techno sad creepy none'.split()


def parse(text):
    """[(name, music, [(voice, words, sound before it or None)])]. A line that makes no sense is skipped, not fatal."""
    ads, sfx = [], None
    for line in text.splitlines():
        line = line.strip()
        if not line or line[0] == '#': continue
        if line.startswith('=='):
            name, _, music = line[2:].partition('|'); music = music.strip()
            ads.append((name.strip(), music if music in MUSIC else 'sunny', [])); sfx = None
        elif not ads: continue
        elif line[0] == '*': sfx = line[1:].strip() if line[1:].strip() in SOUNDS else None
        elif m := re.match(r'(\w+)\s*:\s*(.+)', line):
            if m[1] in CAST: ads[-1][2].append((m[1], m[2], sfx)); sfx = None
    return [a for a in ads if a[0] and a[2]]


def load(own=None):
    with open(os.path.join(os.path.dirname(__file__), 'adverts.txt'), encoding='utf-8') as f: ads = parse(f.read())
    own = own or os.path.join(os.environ.get('XDG_CONFIG_HOME') or os.path.expanduser('~/.config'), 'systemma-fm', 'adverts.txt')
    try:
        with open(own, encoding='utf-8') as f: ads += parse(f.read())
    except (OSError, UnicodeDecodeError): pass
    return ads


class Bag:
    """Plays every advert once before any comes round again."""
    def __init__(self, ads): self.ads, self.left, self.last = ads, [], None
    def draw(self):
        if not self.left:
            self.left = random.sample(self.ads, len(self.ads))
            if len(self.ads) > 1 and self.left[-1] is self.last: self.left.reverse()
        self.last = self.left.pop(); return self.last


# ---------------------------------------------------------------- the studio
SR = 24000


class Studio:
    def __init__(self, np): self.np = np; self.rng = np.random.default_rng(3); self.kit = {}

    def t(self, sec): return self.np.arange(int(sec * SR)) / SR
    def noise(self, sec): return self.rng.uniform(-1, 1, int(sec * SR))

    def band(self, x, lo, hi):      # keep what lies between two frequencies
        np = self.np; n = len(x); f = np.fft.rfft(x, n + 512); hz = np.fft.rfftfreq(n + 512, 1 / SR)
        return np.fft.irfft(f / (1 + (lo / np.maximum(hz, 1)) ** 4) / (1 + (hz / hi) ** 4), n + 512)[:n]

    def heard(self, x):      # how loud it is on a small speaker, which has no bass; quiet stretches do not count
        np = self.np; y = self.band(x, 220, 8000)[:len(x) // 1200 * 1200].reshape(-1, 1200); e = (y ** 2).mean(1); return float(np.sqrt(e[e >= e.max() * .05].mean())) + 1e-6

    def note(self, n, sec, kind):
        """One note. MIDI number, seconds, instrument."""
        key = (n, round(sec, 3), kind)
        if key in self.kit: return self.kit[key]
        np = self.np; f = 440 * 2 ** ((n - 69) / 12); t = self.t(sec + .25); w = 2 * np.pi * f * t; out = np.minimum(1, np.maximum(0, (sec + .25 - t) / .2)); soft = np.minimum(1, t / .006)
        parts = lambda amps, fall=0, det=1: sum(a * np.sin(w * det * (i + 1)) * np.exp(-t * fall * (i + 1)) for i, a in enumerate(amps) if a and f * (i + 1) < SR * .45)
        if kind == 'bass': x = (parts([1, .5, .25, .12], .8) + .3 * np.sin(w)) * np.exp(-t * 2) * soft
        elif kind == 'upright': x = parts([1, .6, .2, .1], 2) * np.exp(-t * 3) * soft
        elif kind == 'piano': x = parts([1, .55, .35, .2, .12, .08, .05], .9, 1.0004) * np.exp(-t * 1.6) * soft
        elif kind == 'rhodes': x = np.sin(w + 1.3 * np.exp(-t * 5) * np.sin(w * 2)) * np.exp(-t * 1.4) * (1 + .2 * np.sin(2 * np.pi * 5 * t)) * soft
        elif kind == 'pluck': x = parts([1, .7, .5, .35, .25, .18, .12, .08], 3.2) * np.exp(-t * 4) * soft
        elif kind == 'twang': x = np.tanh(2 * parts([1, .8, .7, .55, .45, .35, .25, .2, .15], 1.8)) * np.exp(-t * 3) * soft
        elif kind == 'bell': x = (np.sin(w) + .5 * np.sin(w * 2.76) * np.exp(-t * 6) + .3 * np.sin(w * 5.4) * np.exp(-t * 10)) * np.exp(-t * 3.5) * soft
        elif kind == 'chip': x = np.sign(np.sin(w)) * .5 * np.exp(-t * 3)
        elif kind == 'guitar':      # a power chord through a bad amplifier
            x = sum(((f * r * d * t) % 1) * 2 - 1 for r in (1, 1.498, 2) for d in (.997, 1.003)); x = self.band(np.tanh(x * 1.6), 110, 3400) * soft
        elif kind == 'saw': x = self.band(sum(((f * d * t) % 1) * 2 - 1 for d in (.994, 1, 1.007)), 60, 2600) * .6 * soft
        elif kind == 'brass': x = sum(np.sin(w * i) / i * np.minimum(1, t / (.02 + .012 * i)) for i in range(1, 10) if f * i < SR * .45) * (1 + .02 * np.sin(2 * np.pi * 5.5 * t))
        elif kind == 'strings': v = w + .25 * np.sin(2 * np.pi * 5.2 * t); x = sum((np.sin(v * i * d) / i) for i in range(1, 8) for d in (.998, 1.003) if f * i < SR * .45) * .5 * np.minimum(1, t / min(.35, sec * .4))
        elif kind == 'whistle': x = (np.sin(w + .5 * np.sin(2 * np.pi * 6 * t) * np.minimum(1, t * 4)) + self.band(self.noise(len(t) / SR + .01)[:len(t)], f * .9, f * 1.1) * .15) * np.minimum(1, t / .03)
        else: raise KeyError(kind)
        x = x * out; self.kit[key] = x / max(1e-4, np.abs(x).max()); return self.kit[key]

    def drum(self, k):
        if ('drum', k) in self.kit: return self.kit['drum', k]
        np = self.np
        if k == 'kick': t = self.t(.28); x = np.tanh(1.8 * np.sin(2 * np.pi * (48 * t + 4.5 * (1 - np.exp(-t * 32)))) * np.exp(-t * 11))
        elif k == 'snare': t = self.t(.22); x = self.band(self.noise(.22), 900, 9000) * np.exp(-t * 20) + .6 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 28)
        elif k == 'hat': t = self.t(.06); x = self.band(self.noise(.06), 6000, 11500) * np.exp(-t * 70)
        elif k == 'clap': t = self.t(.2); x = self.band(self.noise(.2), 900, 4500) * (np.exp(-t * 26) + sum(np.exp(-np.abs(t - d) * 260) for d in (.0, .012, .024)))
        elif k == 'tom': t = self.t(.6); x = np.tanh(2 * np.sin(2 * np.pi * (62 * t + 3 * (1 - np.exp(-t * 14)))) * np.exp(-t * 6))
        elif k == 'shaker': t = self.t(.08); x = self.band(self.noise(.08), 4000, 10000) * np.sin(np.pi * t / .08)
        elif k == 'crash': t = self.t(1.8); x = self.band(self.noise(1.8), 3000, 11000) * np.exp(-t * 2.6)
        x = x / np.abs(x).max(); self.kit['drum', k] = x; return x

    # key, beats a minute, beats in a bar, chords (semitones above the key, minor or major), who plays
    BEDS = {'rock': (40, 148, 4, [(0, 1), (5, 1), (7, 1), (5, 1)]), 'sunny': (48, 118, 4, [(0, 1), (7, 1), (9, 0), (5, 1)]), 'pharma': (45, 84, 4, [(0, 1), (4, 0), (5, 1), (7, 1)]), 'luxury': (43, 104, 3, [(0, 1), (9, 0), (2, 0), (7, 1)]),
            'action': (38, 126, 4, [(0, 0), (0, 0), (-4, 1), (-2, 1)]), 'march': (46, 112, 4, [(0, 1), (0, 1), (5, 1), (7, 1)]), 'kids': (48, 164, 4, [(0, 1), (9, 0), (5, 1), (7, 1)]), 'lounge': (41, 96, 4, [(2, 0), (7, 1), (0, 1), (9, 0)]),
            'country': (43, 122, 4, [(0, 1), (0, 1), (5, 1), (7, 1)]), 'techno': (45, 130, 4, [(0, 0), (0, 0), (-4, 1), (-2, 1)]), 'sad': (45, 66, 4, [(0, 0), (-4, 1), (3, 1), (-2, 1)]), 'creepy': (45, 88, 3, [(0, 0), (1, 1), (0, 0), (-1, 1)])}
    LEAD = {'rock': 'saw', 'sunny': 'whistle', 'pharma': 'piano', 'luxury': 'strings', 'action': None, 'march': 'brass', 'kids': 'chip', 'lounge': 'rhodes', 'country': 'twang', 'techno': 'saw', 'sad': 'piano', 'creepy': 'bell'}

    def bed(self, kind, sec, seed):
        """A tune long enough for the advert, ending on its last chord."""
        np = self.np; key, bpm, beats, chords = self.BEDS[kind]; R = random.Random(seed); key += R.randrange(-2, 3); q = 60 / bpm; bar = q * beats
        bars = max(2, round((sec - 1.2) / bar)); q *= max(.9, min(1.1, (sec - 1.2) / (bars * bar))); bar = q * beats; out = np.zeros(int((bars * bar + 4) * SR))
        def put(x, at, v):
            i = int(at * SR)
            if 0 <= i < len(out): x = x[:len(out) - i]; out[i:i + len(x)] += x * v
        N = lambda n, at, ln, inst, v: put(self.note(n, ln, inst), at, v); K = lambda k, at, v: put(self.drum(k), at, v)
        scale = [0, 2, 4, 7, 9, 12, 14, 16] if chords[0][1] else [0, 2, 3, 7, 8, 12, 14, 15]
        riff = [(b + o, R.randrange(len(scale))) for b in range(beats * 2) for o in (0, .5) if R.random() < (.75 if o == 0 else .4)] or [(0, 0)]; lead = self.LEAD[kind]
        for b in range(bars):
            root, major = chords[b % 4]; at = b * bar; r = key + root; tri = [r + 12, r + 12 + (4 if major else 3), r + 19]; hi = [n + 12 for n in tri]
            if kind == 'rock':
                for s in range(8): N(r, at + s * q / 2, q * (.42 if s % 4 else .8), 'guitar', .34 if s % 4 else .5); N(r - 12 if r > 43 else r, at + s * q / 2, q / 2, 'bass', .4); K('hat', at + s * q / 2, .22)
                for s in (0, 2, 2.5): K('kick', at + s * q, .8)
                for s in (1, 3): K('snare', at + s * q, .7)
            elif kind == 'sunny':
                for s in (0, 1, 1.5, 2.5, 3, 3.5): [N(n, at + s * q + i * .012, q * .5, 'pluck', .26) for i, n in enumerate(hi)]
                N(r, at, q * 1.6, 'upright', .5); N(r + 7, at + 2 * q, q * 1.6, 'upright', .4); [K('clap', at + s * q, .3) for s in (1, 3)]; [K('kick', at + s * q, .4) for s in (0, 2)]; [K('shaker', at + s * q / 2, .14) for s in range(8)]
            elif kind in ('pharma', 'sad'):
                [N(n, at, bar, 'strings', .16) for n in tri]; N(r, at, bar, 'upright', .3)
                for s, n in enumerate([tri[0], tri[2], hi[0], hi[1], hi[2], hi[1], hi[0], tri[2]] if kind == 'pharma' else [tri[0], None, tri[2], None, hi[1], None, None, None]):
                    if n: N(n, at + s * q / 2, q * 1.5, 'piano', .3)
            elif kind == 'luxury': N(r, at, q * 1.2, 'upright', .5); [N(n, at + s * q, q * .7, 'piano', .2) for s in (1, 2) for n in tri]; [N(n, at, bar, 'strings', .1) for n in hi]
            elif kind == 'action':
                for s in range(16): N(tri[0] + (0, 0, 7, 0, 3, 0, 7, 12)[s % 8], at + s * q / 4, q * .2, 'strings', .28 if s % 4 else .4); N(tri[0] + 12 + (0, 0, 7, 0, 3, 0, 7, 12)[s % 8], at + s * q / 4, q * .2, 'strings', .3)
                [K('tom', at + s * q, .8) for s in ((0, 1.5, 3) if b % 2 else (0, 2, 2.5, 3, 3.5))]
                if b % 2 == 0: N(r, at, bar * 1.4, 'brass', .6); N(r + 7, at, bar * 1.4, 'brass', .35)
            elif kind == 'march':
                for s in range(4): N(r + (7 if s % 2 else 0), at + s * q, q * .6, 'upright', .5); K('kick', at + s * q, .4 if s % 2 == 0 else .15)
                [K('snare', at + s * q / 4, .4 if s % 4 == 0 else .16) for s in (0, 3, 4, 6, 7, 8, 11, 12, 13, 14, 15)]; [N(n, at + s * q, q * .3, 'brass', .13) for s in (.5, 1.5, 2.5, 3.5) for n in tri]
            elif kind == 'kids':
                for s in range(8): N(hi[s % 3] + 12 * (s % 2), at + s * q / 2, q * .3, 'chip', .16); K('hat', at + s * q / 2, .14)
                for s in range(4): N(r + (7 if s % 2 else 0), at + s * q, q * .6, 'bass', .5); K('kick' if s % 2 == 0 else 'clap', at + s * q, .4)
            elif kind == 'lounge':
                [N(n, at + s * q, q * .9, 'rhodes', .18) for s in (0, 1.5, 3) for n in [tri[1], tri[2], r + 22 + major, r + 26]]; [N(r + d, at + s * q, q, 'upright', .5) for s, d in ((0, 0), (1.5, 0), (2, 7), (3.5, 7))]; [K('shaker', at + s * q / 2, .16 if s % 2 else .1) for s in range(8)]
            elif kind == 'country':
                for s in range(4): N(r + (7 if s == 2 else 0), at + s * q, q * .6, 'upright', .5 if s % 2 == 0 else 0); [N(n, at + (s + .5) * q, q * .3, 'twang', .11) for n in tri]; K('snare' if s % 2 else 'kick', at + s * q, .28)
                [K('shaker', at + s * q / 2, .12) for s in range(8)]
            elif kind == 'techno':
                for s in range(4): K('kick', at + s * q, .8); K('hat', at + (s + .5) * q, .3); N(r, at + (s + .5) * q, q * .35, 'bass', .55); N(r, at + (s + .75) * q, q * .2, 'bass', .4)
                [N(n, at + s * q, q * .3, 'saw', .16) for s in (0, .75, 1.5, 2.75) for n in hi]; [K('clap', at + s * q, .4) for s in (1, 3)]
            elif kind == 'creepy': [N(n, at + s * q, q * 1.4, 'bell', .22) for s, n in enumerate(hi)]; N(r - 12, at, bar, 'strings', .3); N(r - 11, at, bar, 'strings', .1)
            if lead and kind not in ('pharma',):
                up = 24 if lead in ('whistle', 'bell') else 12
                for s, d in riff:
                    if (b % 2) * beats <= s < (b % 2 + 1) * beats: N(key + up + scale[d], at + (s % beats) * q, q * .55 if lead != 'strings' else q * 1.1, lead, {'whistle': .24, 'saw': .17, 'chip': .2, 'brass': .3, 'twang': .22, 'strings': .22, 'rhodes': .2, 'piano': .3, 'bell': .25}[lead])
        end = bars * bar; root, major = chords[0] if kind != 'lounge' else (0, 1); r = key + root; inst = {'rock': 'guitar', 'action': 'brass', 'techno': 'saw', 'kids': 'chip', 'march': 'brass', 'sunny': 'bell', 'country': 'twang', 'creepy': 'bell'}.get(kind, 'piano')
        if kind not in ('sad', 'pharma', 'luxury', 'lounge', 'creepy'): K('kick', end, .8); K('crash', end, .3)
        N(r, end, 1.4, 'bass', .5); [N(n, end + i * (.09 if inst in ('piano', 'bell') else 0), 1.6, inst, .3) for i, n in enumerate([r + 12, r + 12 + (4 if major else 3), r + 19, r + 24])]
        k = int((end + 1.9) * SR); out = out[:k]; out[-SR // 2:] *= np.linspace(1, 0, SR // 2)
        return np.tanh(out / self.heard(out) * .15), end

    def sound(self, k):
        if ('fx', k) in self.kit: return self.kit['fx', k]
        np = self.np; s = np.sin; pi2 = 2 * np.pi; ph = lambda f: pi2 * np.cumsum(f) / SR
        if k == 'ding': x = self.note(88, 1.0, 'bell')
        elif k == 'till': x = np.zeros(int(1.1 * SR)); a = self.band(self.noise(.09), 1500, 7000); x[:len(a)] += a * .8; b = self.note(93, .7, 'bell') + self.note(100, .7, 'bell') * .7; i = int(.13 * SR); b = b[:len(x) - i]; x[i:i + len(b)] += b
        elif k == 'boom': t = self.t(2.2); x = np.tanh(3 * s(ph(30 + 60 * np.exp(-t * 5))) * np.exp(-t * 1.8) + self.band(self.noise(2.2), 120, 900) * 6 * np.exp(-t * 3.5)) + self.band(np.tanh(4 * s(ph(70 + 110 * np.exp(-t * 6)))), 150, 900) * .5 * np.exp(-t * 2.5)
        elif k == 'thunder': t = self.t(2.4); x = self.band(self.noise(2.4), 50, 700) * (np.exp(-t * 2) + .7 * np.exp(-np.abs(t - .5) * 5) + .5 * np.exp(-np.abs(t - 1.1) * 4)); c = self.band(self.noise(.2), 1000, 8000) * np.exp(-self.t(.2) * 25); x[:len(c)] += c * .5
        elif k == 'glass':
            t = self.t(1.2); x = self.band(self.noise(1.2), 3000, 11000) * np.exp(-t * 12)
            for i in range(26): d = self.rng.uniform(0, .5) ** 1.5; j = int(d * SR); f = self.rng.uniform(2200, 8000); u = t[:len(t) - j]; x[j:] += s(pi2 * f * u) * np.exp(-u * self.rng.uniform(14, 40)) * .25
        elif k == 'crowd': t = self.t(2.2); x = sum(self.band(self.noise(2.2), f, f * 1.5) * (1 + .5 * s(pi2 * self.rng.uniform(2, 7) * t + i)) for i, f in enumerate((400, 700, 1100, 1700))) * np.minimum(1, t / .3) * np.minimum(1, (2.2 - t) / 1.0); [x.__iadd__(s(ph(np.full(len(t), 1.) * (1500 + 900 * i) + 500 * np.sin(np.minimum(1, np.maximum(0, t - .4 - .4 * i) / .5) * 3.1))) * .12 * (np.abs(t - .7 - .4 * i) < .25)) for i in (0, 1)]
        elif k == 'rev':
            t = self.t(2.1); f = 34 + 62 * (np.maximum(0, np.sin(t * 4.6)) ** 1.2) * np.minimum(1, t * 2) + 20 * t; p = np.cumsum(f) / SR; x = self.band(np.tanh(2.5 * sum(s(pi2 * p * h + h) / h ** .6 for h in (1, 2, 3, 4, 6, 8))) + .25 * self.noise(2.11)[:len(t)] * (.5 + .5 * s(pi2 * p * 2)), 50, 3200) * np.minimum(1, (2.1 - t) / .5)
        elif k == 'siren': t = self.t(2.0); x = self.band(np.sign(s(ph(720 + 320 * s(pi2 * .9 * t)))), 300, 2400) * np.minimum(1, t / .2) * np.minimum(1, (2 - t) / .7)
        elif k == 'boing': t = self.t(.9); x = s(ph(190 + 130 * s(pi2 * 13 * t) * np.exp(-t * 2.5) + 120 * t)) * np.exp(-t * 4)
        elif k == 'horn': t = self.t(.95); x = np.tanh(2 * sum(s(pi2 * f * t * h) / h for f in (370, 466) for h in (1, 2, 3, 4, 5))) * ((t < .22) | (t > .32)) * np.minimum(1, (.95 - t) / .06)
        elif k == 'eagle': t = self.t(1.5); x = s(ph(3000 - 1300 * np.minimum(1, t / 1.2) ** .7 + 160 * s(pi2 * 27 * t))) * np.minimum(1, t / .05) * np.minimum(1, np.maximum(0, 1.4 - t) / .7) * (1 + .4 * self.noise(1.51)[:len(t)])
        elif k == 'error': t = self.t(.62); x = np.sign(s(pi2 * np.where(t < .28, 233, 174) * t)) * ((t < .25) | (t > .3)) * np.minimum(1, (.62 - t) / .05); x = self.band(x, 100, 3000)
        elif k == 'sizzle': t = self.t(1.7); x = self.band(self.noise(1.7), 3500, 10500) * (.5 + .5 * np.abs(self.band(self.noise(1.7), 1, 25)) * 40).clip(0, 1.6) * np.minimum(1, t / .05) * np.minimum(1, (1.7 - t) / .8)
        elif k == 'phone': t = self.t(1.9); x = (s(pi2 * 1400 * t) + s(pi2 * 1870 * t) * .7) * np.abs(np.sign(s(pi2 * 11 * t)) + 1) / 2 * ((t < .6) | ((t > .8) & (t < 1.4))); x = self.band(x, 600, 5000)
        elif k == 'scratch': t = self.t(.5); x = self.band(self.noise(.5), 700, 3500) * np.abs(s(pi2 * 4 * t)) + s(ph(300 + 900 * np.abs(s(pi2 * 4 * t)))) * .4 * np.exp(-t * 3)
        elif k == 'cork': t = self.t(.9); x = s(ph(500 + 900 * np.minimum(1, t / .05))) * np.exp(-t * 45) * 1.4 + self.band(self.noise(.9), 3000, 10000) * .14 * np.minimum(1, t / .08) * np.exp(-t * 4)
        x = x / np.abs(x).max(); x = np.tanh(x * min(6, .3 / self.heard(x))); self.kit['fx', k] = x; return x

    def produce(self, lines, music, name, sr=SR):
        """lines: [(samples, sound before it, is it small print)]. Returns the whole advert and when each line starts."""
        np = self.np; at, cues, bits = (.25 if music == 'none' else 1.0), [], []
        for x, fx, small in lines:
            if fx: s = self.sound(fx); bits.append((at, s, .42)); at += min(len(s) / SR * .55, .85)
            cues.append(round(at, 2)); bits.append((at, x, .8 if small else .92)); at += len(x) / SR + .24
        talk_end = at; total = at + (1.3 if music != 'none' else .3); voice = np.zeros(int((total + 4) * SR)); talk = np.zeros(len(voice))
        for a, x, v in bits: i = int(a * SR); x = x[:len(voice) - i]; voice[i:i + len(x)] += x * v
        for c, (x, _, _) in zip(cues, lines): talk[int(c * SR):int(c * SR) + len(x)] = 1
        if music != 'none':
            m, end = self.bed(music, total, zlib.crc32(name.encode())); n = max(len(m), int(talk_end * SR)); n = min(n, len(voice))
            k = int(.18 * SR); env = np.convolve(np.pad(talk[:n], (k, k), 'edge')[::60], np.ones(2 * k // 60) / (2 * k // 60), 'same'); env = np.interp(np.arange(n), np.arange(len(env)) * 60 - k, env)
            voice[:min(len(m), n)] += m[:n] * (1.0 - .78 * env[:min(len(m), n)])
        else: n = int(total * SR)
        x = np.tanh(voice[:n] * 1.15); return (x / max(1e-4, np.abs(x).max()) * .93).astype('float32'), cues
