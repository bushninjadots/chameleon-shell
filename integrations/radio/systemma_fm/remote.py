"""The remote control. Other programs of the same user (a desktop panel) turn the radio on and tune it through a socket.

One JSON object per line. The socket sits in the user's private runtime folder. Turning the radio on starts the player
(player/player.mjs), turning it off stops it, so a silent radio costs nothing. See the README for the orders.
"""
import json, os, shutil, socket, subprocess, sys, threading, time, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
ORDERS = {'tune', 'step', 'volume', 'records', 'call', 'ask', 'hold', 'release', 'hang', 'ok', 'again'}
KEPT = {'f': 88.1, 'vol': .8, 'records': False, 'met': []}


def put_first(pid, root='/proc'):
    """The thread that makes the sound becomes a real-time one and the others get an ordinary place, as far as the system lets us."""
    try: tasks = os.listdir(f'{root}/{pid}/task')
    except OSError: return
    for t in tasks:
        try:
            with open(f'{root}/{pid}/task/{t}/comm') as f: name = f.read().strip()
            if name.startswith(('pw_out', 'cpal')):
                try: os.sched_setscheduler(int(t), os.SCHED_RR | os.SCHED_RESET_ON_FORK, os.sched_param(5))
                except PermissionError: os.setpriority(os.PRIO_PROCESS, int(t), -10)
            elif os.getpriority(os.PRIO_PROCESS, int(t)) > 0: os.setpriority(os.PRIO_PROCESS, int(t), 0)
        except OSError: pass      # it has ended, or this user may not


class Remote:
    def __init__(self, st, port, path, node=None):
        self.st, self.port, self.path, self.node = st, port, path, node
        self.file = os.path.join(os.path.dirname(st.state_file), 'remote.json'); self.asked = time.monotonic()
        self.p, self.air, self.error, self.on, self.clients, self.lock, self.keep = None, {}, '', False, {}, threading.RLock(), dict(KEPT)
        try:
            with open(self.file) as f: self.keep.update({k: v for k, v in json.load(f).items() if k in KEPT and isinstance(v, (int, float) if k in ('f', 'vol') else type(KEPT[k]))})
        except (OSError, ValueError, AttributeError): pass
        try:
            try: os.unlink(path)
            except FileNotFoundError: pass
            self.s = socket.socket(socket.AF_UNIX); self.s.bind(path); os.chmod(path, 0o600); self.s.listen(8)
        except OSError as e: print('No remote control:', e, file=sys.stderr); self.s = None; return
        threading.Thread(target=self._door, daemon=True).start()

    # ---- the socket
    def _door(self):
        while True:
            try: c, _ = self.s.accept()
            except OSError: return
            threading.Thread(target=self._client, args=(c,), daemon=True).start()

    def _client(self, c):
        c.settimeout(None)
        with self.lock: self.clients[c] = False; self._send(c, self.state())
        try:
            with c.makefile('rb') as r:
                while line := r.readline(65536):
                    try: m = json.loads(line)
                    except ValueError: continue
                    if isinstance(m, dict):
                        try: self.order(c, m)
                        except Exception: traceback.print_exc()
        except OSError: pass
        finally:
            with self.lock: self.clients.pop(c, None); self._watch()
            c.close()

    def _send(self, c, o):
        try: c.sendall(json.dumps(o, ensure_ascii=False).encode() + b'\n', socket.MSG_DONTWAIT)
        except OSError:      # gone, or too slow to be worth waiting for
            try: c.shutdown(socket.SHUT_RDWR)
            except OSError: pass

    def _tell(self, o, watchers=False):
        with self.lock:
            for c, w in list(self.clients.items()):
                if w or not watchers: self._send(c, o)

    def state(self):
        with self.lock: return {'state': {'on': self.on, 'starting': self.on and not self.air, 'error': self.error, 'vol': self.keep['vol'], 'songs': len(self.st.library.files), 'ears': self.st.phone.ears.available(), **(self.air or {k: self.keep[k] for k in ('f', 'records', 'met')})}}

    # ---- orders
    def order(self, c, m):
        do = m.get('do'); self.asked = time.monotonic()
        if do == 'hello':
            from . import stations, VERSION
            return self._send(c, {'hello': {'api': 1, 'version': VERSION, **stations.read(), 'faces': stations.faces()}})
        if do == 'log':
            with self.st.lock: log = list(self.st.log)[-60:][::-1]
            return self._send(c, {'log': [{k: it.get(k) for k in ('id', 'at', 'ts', 'host', 'text', 'fact')} for it in log]})
        if do == 'watch':
            with self.lock: self.clients[c] = bool(m.get('v')); self._watch()
            return
        if do == 'toggle': return self.turn_off() if self.on else self.turn_on()
        if do == 'on': return self.turn_on()
        if do == 'off': return self.turn_off()
        if do == 'test': self.turn_on(); return self._player({'do': 'alert', 'it': self.st.test_alert()})
        if do == 'breaking': return self.st.flash(m.get('items'), (self.air or {}).get('station')) if self.on else None
        if do not in ORDERS: return
        with self.lock:
            if do == 'volume': self.keep['vol'] = max(0., min(1., float(m['v'])))
            if do == 'records' and not self.on: self.keep['records'] = bool(m['v'])
            if do == 'tune' and not self.on: self.keep['f'] = max(86., min(109., float(m['f'])))
            if do == 'step' and not self.on:
                from . import stations
                fs = [s['f'] for s in stations.read()['stations']]; at = self.keep['f']
                self.keep['f'] = min([f for f in fs if f > at + .2] or fs[:1]) if m.get('d', 1) > 0 else max([f for f in fs if f < at - .2] or fs[-1:])
            if do in ('call', 'ask') and not self.on: self.turn_on()
            if self.on: self._player(m)
            self._save()
        if do == 'volume' or not self.on: self._tell(self.state())

    def _watch(self): self._player({'do': 'watch', 'v': any(self.clients.values())})

    def _player(self, m):
        with self.lock:
            if self.p and self.p.poll() is None:
                try: self.p.stdin.write(json.dumps(m).encode() + b'\n'); self.p.stdin.flush()
                except OSError: pass

    def find_node(self):
        for n in (self.node and os.path.join(self.node, 'bin', 'node'), shutil.which('node')):
            if n and os.access(n, os.X_OK):
                try:
                    if int(subprocess.run([n, '-p', 'process.versions.node.split(".")[0]'], capture_output=True, timeout=10, text=True).stdout) >= 20: return n
                except (OSError, ValueError, subprocess.SubprocessError): pass

    def turn_on(self):
        with self.lock:
            if self.on: return
            node = self.find_node()
            if not node: self.error = 'Node.js is missing. Run integrations/radio/station.sh setup, then turn it on again.'; return self._tell(self.state())
            self.on, self.air, self.error = True, {}, ''
            self.p = p = subprocess.Popen([node, os.path.join(HERE, 'player', 'player.mjs'), f'http://127.0.0.1:{self.port}'], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                          env={'PIPEWIRE_PROPS': '{ application.name = "Systemma FM" node.name = "systemma-fm" node.description = "Systemma FM" }', **os.environ})      # its name in the volume mixer
            self._player({'do': 'set', **self.keep}); self._watch(); self._tell(self.state())
        threading.Thread(target=self._listen, args=(p,), daemon=True).start(); threading.Thread(target=self._first, args=(p,), daemon=True).start()

    def _first(self, p):
        """Sound that comes late is heard as a crackle, so the player goes before everything else. Some systems put every
        program called "node" last (ananicy), and may do so again, which is why this is looked after while it plays."""
        waits = iter((.3, .7, 1, 2, 4))
        while self.p is p and p.poll() is None: put_first(p.pid); time.sleep(next(waits, 10))

    def _listen(self, p):
        for line in p.stdout:
            try: m = json.loads(line)
            except ValueError: continue
            with self.lock:
                if self.p is not p: break
                if 'state' in m:
                    self.air = m['state']; before = {k: self.keep[k] for k in KEPT}
                    self.keep.update({k: self.air[k] for k in ('f', 'records', 'met')}); self._tell(self.state())
                    if any(before[k] != self.keep[k] for k in ('records', 'met')): self._save()
                elif 'level' in m: self._tell(m, watchers=True)
        p.wait()
        with self.lock:
            if self.p is p: self.p, self.on, self.air = None, False, {}; self.error = 'The sound stopped. Check that your speakers work, then turn the radio on again.'; self._save(); self._tell(self.state())

    def turn_off(self):
        with self.lock:
            p, self.p, self.on, self.air, self.error = self.p, None, False, {}, ''; self._save(); self._tell(self.state())
        if p:
            try: p.stdin.close()
            except OSError: pass
            try: p.wait(3)
            except subprocess.TimeoutExpired: p.kill(); p.wait()

    def _save(self):
        try:
            os.makedirs(os.path.dirname(self.file), mode=0o700, exist_ok=True)
            with open(self.file + '.new', 'w') as f: json.dump(self.keep, f)
            os.replace(self.file + '.new', self.file)
        except OSError: pass

    def leave(self, rest):
        """True when the radio is off, no panel is open and nobody has asked for anything for `rest` seconds. The door is shut then: the next order starts a new transmitter."""
        with self.lock:
            if self.on or any(self.clients.values()) or time.monotonic() - self.asked < rest: return False
            if self.s:
                try: os.unlink(self.path)
                except OSError: pass
            return True

    def close(self):
        self.turn_off()
        if self.s:
            self.s.close()
            try: os.unlink(self.path)
            except OSError: pass
