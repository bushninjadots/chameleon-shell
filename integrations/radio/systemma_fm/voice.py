"""Speaks a line with Kokoro, on this computer. The model is loaded when someone listens and dropped when they stop."""
import hashlib, io, json, os, re, threading, time, wave
from collections import OrderedDict
from .adverts import CAST, Studio
from .writer import VOICE


KEEP = ('advert', 'ident', 'show')      # said again word for word, so worth keeping on disk
SHELF = 200e6      # bytes
READY = os.path.join(os.path.dirname(__file__), 'spoken')      # the adverts and jingles come already spoken, see make_spoken.py


def behind():
    """This thread, and the model's own that it starts, let everything else go first: the music, a game, the desktop."""
    try: os.setpriority(os.PRIO_PROCESS, threading.get_native_id(), 15)
    except OSError: pass


class Voice:
    def __init__(self, folder, shelf=None):
        self.shelf = shelf
        self.model, self.voices = os.path.join(folder, 'kokoro-v1.0.onnx'), os.path.join(folder, 'voices-v1.0.bin')
        self.k, self.studio, self.last, self.cache, self.lock = None, None, 0, OrderedDict(), threading.Lock()
        threading.Thread(target=self._tidy, daemon=True).start()

    def available(self): return os.path.exists(self.model) and os.path.exists(self.voices)

    # Speaking is the heaviest thing this radio does. A line that will come round again is spoken once and kept.
    def _shelf(self, item):
        if item['kind'] not in KEEP or not self.shelf: return None
        return os.path.join(self.shelf, self.tag(item))

    @staticmethod
    def tag(item):
        what = [1, VOICE.get(item['host']) if item['kind'] != 'advert' else None, item['kind'], item['text'], item.get('parts'), item.get('music'), item.get('sounds')]
        return hashlib.sha1(json.dumps(what).encode()).hexdigest()[:20]

    def _fetch(self, f):
        ready = os.path.join(READY, os.path.basename(f))
        try:
            with open(ready + '.json') as h: cues = json.load(h)
            with open(ready + '.mp3', 'rb') as h: return h.read(), cues
        except (OSError, ValueError): pass
        try:
            with open(f + '.json') as h: cues = json.load(h)
            with open(f + '.wav', 'rb') as h: w = h.read()
            os.utime(f + '.wav'); return (w, cues) if w[:4] == b'RIFF' else None
        except (OSError, ValueError): return None

    def _store(self, f, w, cues):
        try:
            os.makedirs(self.shelf, mode=0o700, exist_ok=True)
            with open(f + '.new', 'wb') as h: h.write(w)
            with open(f + '.json', 'w') as h: json.dump(cues, h)
            os.replace(f + '.new', f + '.wav')
            old = sorted((e.stat().st_mtime, e.stat().st_size, e.path) for e in os.scandir(self.shelf) if e.name.endswith('.wav')); size = sum(o[1] for o in old)
            for _, n, p in old:
                if size <= SHELF: break
                os.remove(p); size -= n
                try: os.remove(p[:-4] + '.json')
                except OSError: pass
        except OSError: pass      # a full disk only costs time

    def _tidy(self):
        while True:
            time.sleep(60)
            with self.lock:
                if self.k and time.monotonic() - self.last > 300: self.k = self.studio = None; import gc; gc.collect()

    def _line(self, np, text, v, speed, lang):
        parts, sr = [], 24000
        for i, bit in enumerate(b for b in re.split(r'\s*\.\.\.\s*', text) if b.strip()):
            if i: parts.append(np.zeros(int(sr * .7), dtype='float32'))
            x, sr = self.k.create(bit, voice=v, speed=speed, lang=lang); parts.append(x)
        x = np.concatenate(parts) if parts else np.zeros(0, dtype='float32')
        return x / max(1e-4, float(np.abs(x).max(initial=0))) * .9

    @staticmethod
    def _down_the_line(np, x):      # a telephone: 350 to 3000 Hz, a little crushed
        f = np.fft.rfft(x); hz = np.fft.rfftfreq(len(x), 1 / 24000); f *= 1 / (1 + (350 / np.maximum(hz, 1)) ** 8) / (1 + (hz / 3000) ** 8)
        y = np.fft.irfft(f, len(x)); y = np.tanh(y / max(1e-4, np.abs(y).max()) * 2.6); return (y * .75 + np.random.default_rng(1).normal(0, .006, len(y))).astype('float32')

    def wav(self, item):
        with self.lock:
            self.last = time.monotonic(); behind()
            if item['id'] in self.cache: self.cache.move_to_end(item['id']); return self.cache[item['id']]
            shelf = self._shelf(item)
            if shelf and (kept := self._fetch(shelf)): self.cache[item['id']], item['cues'] = kept; return kept[0]
            import numpy as np
            if self.k is None:
                import onnxruntime as ort
                from kokoro_onnx import Kokoro
                o = ort.SessionOptions(); o.intra_op_num_threads = max(1, min(4, (os.cpu_count() or 2) // 2)); o.inter_op_num_threads = 1; o.add_session_config_entry('session.intra_op.allow_spinning', '0')      # its threads sleep while they wait
                self.k = Kokoro.from_session(ort.InferenceSession(self.model, o, providers=['CPUExecutionProvider']), self.voices)
            sr, bits, cues, at = 24000, [], [], 0
            if item['kind'] == 'advert':
                self.studio = self.studio or Studio(np); say = lambda who, t: self._line(np, t, CAST[who][0], CAST[who][1], 'en-gb' if CAST[who][0][0] == 'b' else 'en-us')
                x, cues = self.studio.produce([(say(w, t), fx, w == 'small') for (w, t), fx in zip(item['parts'], item['sounds'])], item['music'], item['name']); bits, cast = [x], []
            else: cast = item.get('parts') or [(None, item['text'])]
            for who, text in cast:
                v, speed, lang = VOICE[item['host']]
                if who and who != v: v, speed, lang = who, 1.06, 'en-gb' if who[0] == 'b' else 'en-us'
                x = self._line(np, text, v, speed, lang)
                if item['kind'] == 'show' and v != VOICE['talk'][0]: x = self._down_the_line(np, x)
                cues.append(round(at / sr, 2)); x = np.concatenate([x, np.zeros(int(sr * .22), dtype='float32')]); at += len(x); bits.append(x)
            x = np.concatenate(bits)
            if not len(x): raise ValueError('nothing to say')
            b = io.BytesIO()
            with wave.open(b, 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
            item['cues'] = cues; self.cache[item['id']] = b.getvalue(); self.last = time.monotonic()
            if shelf: self._store(shelf, self.cache[item['id']], cues)
            while len(self.cache) > 24: self.cache.popitem(last=False)
            return self.cache[item['id']]
