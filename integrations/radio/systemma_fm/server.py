"""The transmitter: a tiny web server that only this computer can reach."""
import hashlib, json, mimetypes, os, queue, random, re, threading, time, traceback
from collections import OrderedDict, deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from .machine import Machine
from .newsroom import Desk
from .phone import Phone
from .remote import Remote
from .shows import DJ, WHO
from .voice import Voice
from .writer import Writer, clock

WEB = os.path.join(os.path.dirname(__file__), 'web')
SONGS = ('.mp3', '.ogg', '.opus', '.flac', '.m4a', '.wav')
HOSTS = {'colonel': 'the Colonel', 'gail': 'Gail', 'dub': 'Mama Cache', 'hop': 'Stack Smash', 'talk': 'Doctor Deadlock', 'synth': 'Vera Volt'}
MAX_AGE = {'gail': 900, 'colonel': 6 * 3600, 'null': 6 * 3600}
STALE = {'hour': 300, 'app_open': 900, 'calm': 900, 'write_start': 300, 'usb_in': 1800, 'memory_high': 900, 'battery_low': 900, 'offline': 900}   # news that goes off quickly


class Library:
    def __init__(self, folder): self.folder, self.files, self.by_id, self.recent, self.lock = folder, [], {}, deque(maxlen=200), threading.Lock()

    def scan(self):
        out = []
        for d, ds, fs in os.walk(self.folder):
            ds[:] = [x for x in ds if not x.startswith('.')]
            out += [os.path.join(d, f) for f in fs if f.lower().endswith(SONGS)]
            if len(out) > 50000: break
        ids = {hashlib.sha1(os.fsencode(p)).hexdigest()[:12]: p for p in out}      # an id stays with its song when the folder changes
        with self.lock: self.by_id, self.files = ids, list(ids)

    def watch(self):
        while True:
            try: self.scan()
            except OSError: pass
            time.sleep(300)

    def info(self, i):
        p = self.by_id[i]; title, artist = None, None
        try:
            import mutagen
            t = mutagen.File(p, easy=True)
            if t: title, artist = (t.get('title') or [None])[0], (t.get('artist') or [None])[0]
        except Exception: pass     # unreadable tags fall back to the file name
        if not title:
            n = re.sub(r'^\d+[\s.\-_]+', '', os.path.splitext(os.path.basename(p))[0]).replace('_', ' ')
            a, sep, b = n.partition(' - '); title, artist = (b, a) if sep else (n, artist)
        return dict(id=i, title=re.sub(r'\s*[\[(].*?[\])]', '', title).strip() or title, artist=artist)

    def pick(self):
        if not self.files: return None
        for _ in range(20):
            i = random.choice(self.files)
            if i not in list(self.recent)[-min(200, len(self.files) - 1):]: break
        self.recent.append(i); return self.info(i)


class Station:
    def __init__(self, model_dir, music, state_file, root='/', ignore=(), ai=None, shelf=None):
        self.phone = Phone(model_dir, ai)
        self.writer, self.voice, self.library = Writer(), Voice(model_dir, shelf), Library(music)
        self.desk = Desk(self.phone.brain)
        self.items, self.log, self.queue = OrderedDict(), deque(maxlen=150), {h: deque(maxlen=30) for h in ('colonel', 'gail', 'null')}
        self.clients, self.lock, self.state_file, self.dirty = set(), threading.RLock(), state_file, False
        self.n = int(time.time() * 10); self.idles = {}
        try:
            with open(state_file) as f:
                for it in json.load(f): self.log.append(it); self.items[it['id']] = it
        except (OSError, ValueError): pass
        self.machine = Machine(self.happened, root, ignore)

    def start(self):
        self.machine.prime()
        threading.Thread(target=self.machine.run, args=(lambda: bool(self.clients),), daemon=True).start()
        threading.Thread(target=self._save, daemon=True).start()
        threading.Thread(target=self.library.watch, daemon=True).start()
        threading.Thread(target=self._tidy, daemon=True).start()

    def _tidy(self):
        while True: time.sleep(60); self.phone.tidy()

    def _save(self):
        while True: time.sleep(20); self.save()

    def save(self):
        with self.lock:
            if not self.dirty: return
            data, self.dirty = list(self.log), False
            try:
                os.makedirs(os.path.dirname(self.state_file), mode=0o700, exist_ok=True)
                with open(os.open(self.state_file + '.new', os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), 'w') as f: json.dump(data, f)      # nobody else's business
                os.replace(self.state_file + '.new', self.state_file)
            except OSError: traceback.print_exc()

    def add(self, it):
        with self.lock:
            self.n += 1; it.update(id=self.n, ts=time.time(), at=time.strftime('%H:%M')); self.items[self.n] = it
            while len(self.items) > 400: self.items.popitem(last=False)
        return it

    def happened(self, kind, data):
        for it in self.writer.event(kind, data):
            self.add(it)
            with self.lock:
                if kind == 'hour': self.queue['colonel'].append(it); continue      # the time is not news
                self.log.append(it); self.dirty = True
                if it['host'] in self.queue: self.queue[it['host']].append(it)
            self.tell('alert' if it['host'] == 'alert' else 'log', it)

    def tell(self, name, data):
        with self.lock: targets = list(self.clients)
        for q in targets:
            try: q.put_nowait((name, data))
            except queue.Full: pass

    def flash(self, items, station=None):
        """Breaking news, from the shell: heard on whatever station is on."""
        it = self.desk.flash(items, station, HOSTS)
        if it: self.tell('flash', self.add(it))

    def next(self, host):
        now = time.time()
        if host == 'max': return self.add(self.writer.advert(host) if self.writer.breaks.get(host) else self.desk.next(lambda: self.writer.advert(host), lambda: self.writer.ident(host)))
        if host in DJ:
            with self.machine.lock: return self.add(self.writer.show(host, self.machine.state, self.machine.disks))
        with self.lock:
            q = self.queue.get(host, ())
            while q:
                it = q.pop() if host == 'gail' else q.popleft()     # weather is freshest first
                if host == 'gail': q.clear()     # nobody wants yesterday's forecast
                age = now - it['ts']
                if age > min(MAX_AGE[host], STALE.get(it['kind'], 1e9)): continue
                if host == 'colonel' and age > 1800: it = self.add({**it, 'text': f"From the ledger, {clock(time.localtime(it['ts']))}. {it['text']}"}); it['at'] = time.strftime('%H:%M', time.localtime(it['ts']))
                return it
        n = self.idles[host] = self.idles.get(host, 0) + 1
        if host == 'engine' or self.writer.breaks.get(host) or host != 'null' and n % 5 == 4: return self.add(self.writer.advert(host))     # crime does not pay the rent
        with self.machine.lock: return self.add(self.writer.idle(host, self.machine.state, self.machine.disks))

    def snapshot(self):
        with self.machine.lock: return dict(self.machine.state, songs=len(self.library.files))

    def call(self, host, q):
        s = self.snapshot()
        with self.lock: log = list(self.log)
        return self.add(self.phone.pick_up(host, q, s, self.machine.disks, log, self.desk.answer(q) if host == 'max' else None))

    def test_alert(self):
        d = max(self.machine.disks, key=lambda d: d['used'], default=dict(mount='/', used=.5, free=1e11)); pct = round(d['used'] * 100)
        from .writer import words, size, size_short
        name = 'home drive' if d['mount'].startswith('/home') else 'main drive'
        return self.add(dict(host='alert', kind='test', title='This is only a test', more=f"{d['mount']} is {pct}% full, with {size_short(d['free'])} left. A real alert comes on at 97%.", fact='test',
                             text=f"This is not part of the show. But it is only a test. Your {name} is {words(pct)} percent full, with {size(d['free'])} left. As you were."))


def handler(st, port):
    hosts = {f'127.0.0.1:{port}', f'localhost:{port}'}

    class H(BaseHTTPRequestHandler):
        protocol_version = 'HTTP/1.1'
        def log_message(self, *a): pass

        def send(self, body, kind='application/json', code=200, extra=()):
            if not isinstance(body, bytes): body = json.dumps(body, ensure_ascii=False).encode()
            self.send_response(code); self.send_header('Content-Type', kind); self.send_header('Content-Length', str(len(body)))
            self.send_header('X-Content-Type-Options', 'nosniff'); self.send_header('Cache-Control', 'no-cache')
            for k, v in extra: self.send_header(k, v)
            self.end_headers()
            if self.command != 'HEAD': self.wfile.write(body)

        def do_GET(self):
            # Other websites must not be able to read this machine through the browser.
            if self.headers.get('Host') not in hosts or self.headers.get('Sec-Fetch-Site') in ('cross-site', 'same-site'): return self.send({'error': 'this radio is local'}, code=403)
            try: self.route(self.path.split('?')[0])
            except (BrokenPipeError, ConnectionResetError, TimeoutError): self.close_connection = True
            except Exception:
                traceback.print_exc(); self.close_connection = True
                try: self.send({'error': 'something went wrong, see the transmitter log'}, code=500)
                except OSError: pass

        def route(self, p):
            if p == '/api/hello':
                with st.lock: log = list(st.log)[::-1]
                return self.send(dict(live=True, voice=st.voice.available(), ears=st.phone.ears.available(), brain=st.phone.brain.available(), songs=len(st.library.files), folder=st.library.folder, log=log, state=st.snapshot()))
            if p == '/api/live': return self.live()
            if p == '/api/test-alert': return self.send(st.test_alert())
            if m := re.fullmatch(r'/api/next/(colonel|gail|null|dub|hop|talk|synth|max|engine)', p): return self.send(st.next(m[1]))
            if m := re.fullmatch(r'/api/voice/(\d+)\.wav', p):
                it = st.items.get(int(m[1]))
                if not it: return self.send({'error': 'gone'}, code=404)
                if not st.voice.available(): return self.send({'error': 'the voices are not installed'}, code=503)
                w = st.voice.wav(it); return self.send(w, 'audio/wav' if w[:4] == b'RIFF' else 'audio/mpeg', extra=[('X-Cues', ','.join(map(str, it.get('cues', []))))])
            if m := re.fullmatch(r'/api/record/([0-9a-f]{12}|first)', p):
                t = st.library.pick()
                if not t: return self.send({'error': 'no songs found', 'folder': st.library.folder}, code=404)
                prev = st.library.info(m[1]) if m[1] in st.library.by_id else None
                return self.send(dict(track=t, link=st.add(st.writer.link(prev, t))))
            if (m := re.fullmatch(r'/api/song/([0-9a-f]{12})', p)) and m[1] in st.library.by_id: return self.song(st.library.by_id[m[1]])
            f = 'index.html' if p == '/' else p[1:]
            if re.fullmatch(r'[\w-]+\.(html|js|css|json|woff2|svg)', f) and os.path.exists(os.path.join(WEB, f)):
                with open(os.path.join(WEB, f), 'rb') as h: return self.send(h.read(), (mimetypes.guess_type(f)[0] or 'font/woff2') + ('' if f.endswith('woff2') else '; charset=utf-8'))
            self.send({'error': 'nothing on this frequency'}, code=404)
        def do_POST(self):
            # only the radio's own page may phone in
            self.close_connection = True
            if self.headers.get('Host') not in hosts or self.headers.get('Origin') not in {'http://' + h for h in hosts}: return self.send({'error': 'this radio is local'}, code=403)
            n = int(self.headers.get('Content-Length') or 0) if (self.headers.get('Content-Length') or '0').isdigit() else 0
            if not 0 < n <= 1_300_000: return self.send({'error': 'that call was too long'}, code=413)      # 40 seconds
            try:
                body = self.rfile.read(n); p = self.path
                if p == '/api/hear': return self.send({'text': st.phone.ears.hear(body)}) if st.phone.ears.available() else self.send({'error': 'speech recognition is not installed'}, code=503)
                if m := re.fullmatch(r'/api/call/(\w+)', p):
                    q = json.loads(body).get('q')
                    if m[1] in WHO and isinstance(q, str) and q.strip(): return self.send(st.call(m[1], q))
                self.send({'error': 'nobody at this number'}, code=404)
            except (BrokenPipeError, ConnectionResetError): pass
            except ValueError: self.send({'error': 'the line was bad'}, code=400)
            except Exception:
                traceback.print_exc()
                try: self.send({'error': 'the line went dead'}, code=500)
                except OSError: pass

        def do_HEAD(self): return self.send({'error': 'just listen'}, code=405)

        def song(self, path):
            size = os.path.getsize(path); a, b, code = 0, size - 1, 200
            if (m := re.fullmatch(r'bytes=(\d+)-(\d*)', self.headers.get('Range', ''))) and int(m[1]) < size and (not m[2] or int(m[2]) >= int(m[1])): a, b, code = int(m[1]), min(int(m[2] or b), b), 206
            self.send_response(code); self.send_header('Content-Type', mimetypes.guess_type(path)[0] or 'audio/ogg'); self.send_header('Content-Length', str(b - a + 1)); self.send_header('Accept-Ranges', 'bytes')
            if code == 206: self.send_header('Content-Range', f'bytes {a}-{b}/{size}')
            self.end_headers()
            with open(path, 'rb') as f:
                f.seek(a); left = b - a + 1
                while left > 0 and (c := f.read(min(65536, left))): self.wfile.write(c); left -= len(c)

        def live(self):
            q = queue.Queue(50)
            with st.lock: st.clients.add(q)
            self.send_response(200); self.send_header('Content-Type', 'text/event-stream'); self.send_header('Cache-Control', 'no-store'); self.send_header('Connection', 'close'); self.end_headers(); self.close_connection = True
            put = lambda n, d: (self.wfile.write(f'event: {n}\ndata: {json.dumps(d, ensure_ascii=False)}\n\n'.encode()), self.wfile.flush())
            try:
                while True:
                    put('state', st.snapshot())
                    end = time.monotonic() + .5
                    while (w := end - time.monotonic()) > 0:
                        try: put(*q.get(timeout=w))
                        except queue.Empty: break
            finally:
                with st.lock: st.clients.discard(q)
    return H


REST = 180      # seconds without a listener before the transmitter leaves by itself. The shell starts it again when someone wants it


def serve(st, port, sock=None, node=None, rest=REST):
    class S(ThreadingHTTPServer): daemon_threads = True
    s = S(('127.0.0.1', port), handler(st, port)); st.start()
    remote = Remote(st, port, sock, node) if sock else None

    def quiet():
        last = time.monotonic()
        while True:
            time.sleep(min(10, rest / 4)); now = time.monotonic()
            if st.clients: last = now      # a browser, or the player
            if now - last >= rest and (not remote or remote.leave(rest)): return s.shutdown()
    threading.Thread(target=quiet, daemon=True).start()
    try: s.serve_forever()
    finally:
        if remote: remote.close()
        st.save(); st.phone.brain.tidy(force=True)
