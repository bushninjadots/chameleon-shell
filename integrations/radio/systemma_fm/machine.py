"""Reads the machine from /proc and /sys and notices when something happens.

Only program names are read, never command lines, window titles or file names.
Everything can be pointed at another root folder, which is how the tests fake heat and batteries.
"""
import json, os, re, shutil, subprocess, threading, time, traceback
from collections import defaultdict, deque

BUILDERS = {'rustc', 'cargo', 'cc1', 'cc1plus', 'clang', 'clang++', 'ld', 'lld', 'ld.lld', 'mold', 'ninja', 'make', 'cmake',
            'javac', 'go', 'tsc', 'esbuild', 'zig', 'ghc', 'swiftc', 'gcc', 'g++', 'moc'}
NAMES = {'firefox': 'Firefox', 'firefox-bin': 'Firefox', 'chrome': 'Chrome', 'chromium': 'Chromium', 'brave': 'Brave', 'steam': 'Steam',
         'steamwebhelper': 'Steam', 'spotify': 'Spotify', 'discord': 'Discord', 'code': 'VS Code', 'code-oss': 'VS Code', 'codium': 'VSCodium',
         'obs': 'OBS', 'blender': 'Blender', 'gimp': 'GIMP', 'vlc': 'VLC', 'mpv': 'M P V', 'telegram-desktop': 'Telegram', 'slack': 'Slack',
         'thunderbird': 'Thunderbird', 'krita': 'Krita', 'inkscape': 'Inkscape', 'kitty': 'Kitty', 'alacritty': 'Alacritty', 'foot': 'Foot',
         'ghostty': 'Ghostty', 'wezterm-gui': 'WezTerm', 'nvim': 'Neovim', 'zed-editor': 'Zed', 'godot': 'Godot', 'soffice.bin': 'LibreOffice',
         'quickshell': 'Quickshell', 'hyprland': 'Hyprland', 'gnome-shell': 'the GNOME shell', 'plasmashell': 'the Plasma shell', 'kwin_wayland': 'KWin',
         'ollama': 'Ollama', 'docker': 'Docker', 'dockerd': 'Docker', 'signal-desktop': 'Signal', 'zoom': 'Zoom', 'lutris': 'Lutris', 'heroic': 'Heroic',
         'claude': 'Claude', 'node': 'Node', 'postgres': 'Postgres', 'rustc': 'the Rust compiler', 'cc1plus': 'the C++ compiler', 'cc1': 'the C compiler', 'electron': 'an Electron app', 'gamescope': 'Gamescope', 'obsidian': 'Obsidian'}
APPS = {'firefox', 'firefox-bin', 'chrome', 'chromium', 'brave', 'steam', 'spotify', 'discord', 'code', 'code-oss', 'codium', 'obs', 'blender', 'gimp', 'vlc',
        'telegram-desktop', 'slack', 'thunderbird', 'krita', 'inkscape', 'zed-editor', 'godot', 'soffice.bin', 'signal-desktop', 'zoom', 'lutris', 'heroic', 'obsidian'}
REAL_FS = {'ext4', 'ext3', 'ext2', 'btrfs', 'xfs', 'f2fs', 'zfs', 'ntfs', 'ntfs3', 'vfat', 'exfat', 'bcachefs', 'fuseblk'}


# Linux cuts program names to 15 letters, and Firefox runs its tabs under names of their own
NAMES.update({k[:15]: v for k, v in NAMES.items()}); APPS |= {a[:15] for a in APPS}
TABS = {'Isolated Web Co', 'Web Content', 'WebExtensions', 'Privileged Cont', 'RDD Process', 'Socket Process', 'Utility Process', 'Isolated Servic', 'file:// Content', 'firefox-bin'}


def program(comm):
    if comm in TABS: return 'firefox'
    if comm.startswith('.') and '-wrap' in comm: comm = comm[1:comm.rindex('-wrap')]     # NixOS
    return comm


def friendly(comm):
    c = comm.lower()
    if c in NAMES:
        return NAMES[c]
    return re.sub(r'\s+', ' ', re.sub(r'[^A-Za-z0-9 ]', ' ', comm)).strip() or 'something without a name'


class Machine:
    def __init__(self, emit, root='/', ignore=()):
        self.emit, self.root, self.ignore = emit, root, {i.lower() for i in ignore}
        self.state = dict(cpu=0, cores=[0], temp=None, mem=0, swap=0, rx=0, tx=0, read=0, write=0, fan=None, gpu=None, battery=None, plugged=None,
                          building=False, procs=0, zombies=0, hungry=None, uptime=0, top=None, refused=0, born=0, asleep=0)
        self.prev, self.ptimes, self.t_fast, self.t_slow = {}, {}, None, None
        self.above, self.since, self.cool = {}, {}, {}
        self.groups, self.first_scan, self.base = {}, True, {}
        self.build = None; self.flow = {}; self.online = None; self.wall = None
        self.hour = time.localtime().tm_hour
        self.temp_file, self.fan_file, self.gpu_file = self._find_heat()
        self.disks, self.lock = [], threading.Lock()

    # ---- files
    def _p(self, *a): return os.path.join(self.root, *a)

    def _read(self, *a):
        try:
            with open(self._p(*a), errors='replace') as f:
                return f.read()
        except OSError:
            return ''

    def _ls(self, *a):
        try:
            return sorted(os.listdir(self._p(*a)))
        except OSError:
            return []

    def _find_heat(self):
        best, fan, gpu = (99, None), None, None
        want = {'coretemp': 0, 'k10temp': 0, 'zenpower': 0, 'cpu_thermal': 1, 'thinkpad': 2, 'acpitz': 3}
        for h in self._ls('sys/class/hwmon'):
            d = f'sys/class/hwmon/{h}'; name = self._read(d, 'name').strip()
            for f in self._ls(d):
                if re.fullmatch(r'temp\d+_input', f) and name in want:
                    lab = self._read(d, f.replace('input', 'label')).lower()
                    score = want[name] + (0 if any(k in lab for k in ('package', 'tctl', 'tdie')) else .5)
                    if score < best[0]: best = (score, f'{d}/{f}')
                if fan is None and re.fullmatch(r'fan\d+_input', f) and self._read(d, f).strip() not in ('', '0'):
                    fan = f'{d}/{f}'
        if best[1] is None:
            for z in self._ls('sys/class/thermal'):
                if self._read('sys/class/thermal', z, 'type').strip() in ('x86_pkg_temp', 'cpu-thermal', 'acpitz'):
                    best = (9, f'sys/class/thermal/{z}/temp'); break
        for c in self._ls('sys/class/drm'):
            if self._read('sys/class/drm', c, 'device/gpu_busy_percent').strip():
                gpu = f'sys/class/drm/{c}/device/gpu_busy_percent'; break
        return best[1], fan, gpu

    # ---- events with a memory, so nothing is announced twice in a row
    def _say(self, kind, wait=600, key='', **data):
        now = time.monotonic(); k = kind + str(key)
        if now - self.cool.get(k, -1e9) < wait: return
        self.cool[k] = now; self.emit(kind, data)

    def _held(self, key, true, secs):
        """True once, when a condition has been true for `secs`."""
        now = time.monotonic()
        if not true:
            self.since.pop(key, None); return False
        t = self.since.setdefault(key, now)
        if t is not None and now - t >= secs:
            self.since[key] = None; return True
        return False

    # ---- quick readings, twice a second while someone listens
    def fast(self):
        s, now = self.state, time.monotonic(); dt = now - self.t_fast if self.t_fast else 0; self.t_fast = now
        cores, total = [], 0
        for line in self._read('proc/stat').splitlines():
            if line.startswith('cpu'):
                k, *v = line.split(); v = [int(x) for x in v[:8]]; idle, al = v[3] + v[4], sum(v)
                pi, pa = self.prev.get(k, (idle, al)); self.prev[k] = (idle, al)
                u = 1 - (idle - pi) / (al - pa) if al > pa else 0; u = min(1, max(0, u))
                if k == 'cpu': total = u
                else: cores.append(round(u, 3))
            elif line.startswith('processes'): s['born'] = int(line.split()[1])
        s['cpu'], s['cores'] = round(total, 3), cores or [total]
        rx = tx = rd = wr = 0
        for line in self._read('proc/net/dev').splitlines()[2:]:
            n, _, r = line.partition(':'); n = n.strip()
            if re.match(r'(lo|docker|veth|br-|virbr|tun|tap|wg|tailscale)', n) or not r: continue
            r = r.split(); rx += int(r[0]); tx += int(r[8])
        for line in self._read('proc/diskstats').splitlines():
            p = line.split()
            if len(p) > 9 and re.fullmatch(r'(sd[a-z]+|vd[a-z]+|nvme\d+n\d+|mmcblk\d+)', p[2]): rd += int(p[5]) * 512; wr += int(p[9]) * 512
        for k, v in (('rx', rx), ('tx', tx), ('read', rd), ('write', wr)):
            if dt: s[k] = max(0, round((v - self.prev.get(k, v)) / dt))
            self.prev[k] = v
        if self.temp_file:
            v = self._read(self.temp_file).strip(); s['temp'] = round(int(v) / 1000) if v.lstrip('-').isdigit() else None
        if self.fan_file:
            v = self._read(self.fan_file).strip(); s['fan'] = int(v) if v.isdigit() else None
        if self.gpu_file:
            v = self._read(self.gpu_file).strip(); s['gpu'] = int(v) / 100 if v.isdigit() else None
        mem = dict(re.findall(r'(\w+):\s+(\d+)', self._read('proc/meminfo'))); g = lambda k: int(mem.get(k, 0))
        if g('MemTotal'):
            s['mem'] = round(1 - g('MemAvailable') / g('MemTotal'), 3); s['mem_total'] = g('MemTotal') * 1024; s['mem_free'] = g('MemAvailable') * 1024
            s['swap'] = round(1 - g('SwapFree') / g('SwapTotal'), 3) if g('SwapTotal') else 0
        s['uptime'] = int(float((self._read('proc/uptime').split() or ['0'])[0]))
        self._notice(dt)

    def _notice(self, dt):
        s = self.state; t = s['temp']
        if t is not None:
            for lim in (70, 80, 90):
                if self._held(f'hot{lim}', t >= lim, 4) and t < lim + 10 + 90 * (lim == 90): self._say('hot', 900, lim, temp=t, limit=lim, top=s['top'])
            if t >= 78: self.above['heat'] = max(t, self.above.get('heat', 0))
            if 'heat' in self.above and self._held('cooled', t < 62, 10): self._say('cooled', 900, temp=t, was=self.above.pop('heat'))
        if self._held('busy', s['cpu'] > .8 and not self.build, 10): self._say('busy', 900, cpu=round(s['cpu'] * 100), top=s['top'])
        if s['cpu'] > .8: self.above['cpu'] = 1
        if 'cpu' in self.above and self._held('calm', s['cpu'] < .15, 20): self.above.pop('cpu'); self._say('calm', 900, cpu=round(s['cpu'] * 100))
        if self._held('mem', s['mem'] > .88, 8): self._say('memory_high', 1800, mem=round(s['mem'] * 100), top=self._hungriest())
        if self._held('swap', s['swap'] > .5, 10): self._say('swapping', 3600, swap=round(s['swap'] * 100))
        for k, floor in (('rx', 3e6), ('tx', 2e6), ('write', 60e6)):   # long transfers have a start and an end
            f, rate = self.flow.get(k), s[k]
            if rate > floor:
                if not f: f = self.flow[k] = dict(start=time.monotonic(), bytes=0, told=False)
                f['quiet'] = None; f['bytes'] += rate * dt
                if not f['told'] and time.monotonic() - f['start'] > 8: f['told'] = True; self._say(k + '_start', 300, rate=rate)
            elif f:
                f['quiet'] = f.get('quiet') or time.monotonic()
                if time.monotonic() - f['quiet'] > 6:
                    if f['told'] and f['bytes'] > 2e8: self._say(k + '_end', 300, bytes=f['bytes'])
                    self.flow.pop(k)
        # the wall clock jumping past the monotonic clock means the machine slept
        gap = time.time() - time.monotonic()
        if self.wall is not None and gap - self.wall > 60: self._say('woke', 60, slept=gap - self.wall)
        self.wall = gap
        h = time.localtime().tm_hour
        if h != self.hour: self.hour = h; self._say('hour', 60, hour=h)

    # ---- slower readings, every few seconds
    def slow(self):
        s, now = self.state, time.monotonic(); dt = now - self.t_slow if self.t_slow else 0; self.t_slow = now
        tick, page = os.sysconf('SC_CLK_TCK'), os.sysconf('SC_PAGE_SIZE'); mine = os.getpid()
        groups, times, zombies, asleep, n = defaultdict(lambda: dict(cpu=0, mem=0, n=0)), {}, 0, 0, 0
        for pid in self._ls('proc'):
            if not pid.isdigit() or int(pid) == mine: continue
            st = self._read('proc', pid, 'stat'); i, j = st.find('('), st.rfind(')')
            if j < 0: continue
            comm, f = program(st[i + 1:j]), st[j + 2:].split(); n += 1
            if f[0] == 'Z': zombies += 1
            if f[0] in 'SI': asleep += 1
            if f[1] in ('0', '2') and int(pid) != 1: continue     # kernel threads
            if f[1] == str(mine): continue     # the radio's own AI model is not news
            key = (pid, f[19]); times[key] = int(f[11]) + int(f[12])
            m = self._read('proc', pid, 'statm').split(); g = groups[comm]
            g['mem'] += (int(m[1]) - int(m[2])) * page if len(m) > 2 else 0; g['n'] += 1
            if dt and key in self.ptimes: g['cpu'] += (times[key] - self.ptimes[key]) / tick / dt
            elif dt: g['cpu'] += min(times[key] / tick / dt, 1)
        self.ptimes = times; s['procs'], s['zombies'], s['asleep'] = n, zombies, asleep
        top = max(groups.items(), key=lambda kv: kv[1]['cpu'], default=(None, None))
        s['top'] = friendly(top[0]) if top[0] and top[1]['cpu'] > .25 and top[0].lower() not in self.ignore else None
        self._programs(groups, now); self.groups = groups
        big = max((k for k in groups if k.lower() not in self.ignore), key=lambda k: groups[k]['mem'], default=None)
        s['hungry'] = [friendly(big), groups[big]['mem']] if big and groups[big]['mem'] > 3e8 else None
        lines = [l.split()[1:] for l in self._read('proc/net/snmp').splitlines() if l.startswith('Tcp:')]
        if len(lines) == 2: s['refused'] = int(dict(zip(*lines)).get('AttemptFails', 0))
        self._power(); self._net(); self._disks()

    def _hungriest(self):
        g = {k: v for k, v in self.groups.items() if k.lower() not in self.ignore}
        return friendly(max(g, key=lambda k: g[k]['mem'])) if g else None

    def _programs(self, groups, now):
        b = {c: g for c, g in groups.items() if c in BUILDERS}; hot = sum(g['cpu'] for g in b.values())
        if self.build:
            if b and hot > .05: self.build['last'] = now; self.build['peak'] = max(self.build['peak'], self.state['temp'] or 0)
            elif now - self.build['last'] > 6:
                d = self.build; self.build = None
                if d['told']: self._say('build_end', 30, secs=d['last'] - d['start'], peak=d['peak'] or None, tool=d['tool'])
        elif hot > .6:
            lead = max(b, key=lambda c: b[c]['cpu']); tool = {'rustc': 'Rust', 'cargo': 'Rust', 'cc1': 'C', 'cc1plus': 'C++', 'clang++': 'C++', 'g++': 'C++', 'javac': 'Java', 'go': 'Go', 'tsc': 'TypeScript'}.get(lead)
            self.build = dict(start=now, last=now, peak=self.state['temp'] or 0, told=False, tool=tool)
        if self.build and not self.build['told'] and now - self.build['start'] >= 4:
            self.build['told'] = True; self._say('build_start', 120, tool=self.build['tool'], temp=self.state['temp'])
        self.state['building'] = bool(self.build)
        for c, g in groups.items():
            if c.lower() in self.ignore: continue
            if c in APPS and c not in self.groups and not self.first_scan: self._say('app_open', 900, c, app=friendly(c))
            t0, m0 = self.base.get(c, (now, g['mem']))
            if now - t0 > 300 or g['mem'] < m0: t0, m0 = now, g['mem']
            if g['mem'] - m0 > 7e8 and not self.first_scan and c not in BUILDERS: self._say('memory_grab', 1800, c, app=friendly(c), bytes=g['mem'] - m0); t0, m0 = now, g['mem']
            self.base[c] = (t0, m0)
        for c in [c for c in self.groups if c in APPS and c not in groups and c.lower() not in self.ignore]: self._say('app_close', 900, c, app=friendly(c))
        self.first_scan = False

    def _power(self):
        s = self.state; was = s['plugged']
        for d in self._ls('sys/class/power_supply'):
            r = lambda f: self._read('sys/class/power_supply', d, f).strip()
            if r('type') == 'Battery' and r('scope') != 'Device' and r('capacity').isdigit(): s['battery'] = int(r('capacity')); s['plugged'] = r('status') != 'Discharging'
        if s['battery'] is None: return
        if was is not None and was != s['plugged']: self._say('plugged' if s['plugged'] else 'unplugged', 120, battery=s['battery'])
        if self._held('batt', not s['plugged'] and s['battery'] <= 20, 1): self._say('battery_low', 1800, battery=s['battery'])
        if self._held('batt!', not s['plugged'] and s['battery'] <= 7, 1): self._say('alert_battery', 1800, battery=s['battery'])
        if s['plugged'] and self._held('full', s['battery'] >= 99, 1): self._say('battery_full', 43200)

    def _net(self):
        up = any(l.split()[1] == '00000000' for l in self._read('proc/net/route').splitlines()[1:] if len(l.split()) > 1)
        if not up: up = any(l.startswith('0' * 32 + ' 00') and not l.endswith(' lo') for l in self._read('proc/net/ipv6_route').splitlines())
        if self.online is True and self._held('off', not up, 5): self.online = False; self._say('offline', 60)
        elif self.online is False and up: self.online = True; self._say('online', 60)
        elif self.online is None: self.online = up

    def _disks(self):
        seen, out = set(), []
        for l in self._read('proc/mounts').splitlines():
            dev, mount, fs, opts, *_ = l.split(' ')
            if fs not in REAL_FS or dev in seen or mount.startswith('/boot') or mount.startswith('/efi') or 'ro' in opts.split(','): continue
            try: u = shutil.disk_usage(mount.replace('\\040', ' '))
            except OSError: continue
            if u.total < 2e9: continue
            seen.add(dev); out.append(dict(mount=mount, used=round(u.used / (u.used + u.free), 3), free=u.free))
        self.disks = out
        for d in out:
            pc = round(d['used'] * 100); name = 'home drive' if d['mount'].startswith('/home') else 'main drive' if d['mount'] == '/' else 'drive called ' + friendly(os.path.basename(d['mount']))
            if self._held('full' + d['mount'], d['used'] >= .97 or d['free'] < 1e9, 1): self._say('alert_disk', 21600, d['mount'], pct=pc, free=d['free'], name=name, mount=d['mount'])
            elif self._held('fill' + d['mount'], .9 <= d['used'] < .97, 1): self._say('disk_filling', 43200, d['mount'], pct=pc, free=d['free'], name=name)
        if self._held('melt', (self.state['temp'] or 0) >= 97, 5): self._say('alert_heat', 1800, temp=self.state['temp'])

    # ---- the system journal, where it can be read
    PAT = [(r'Process \d+ \(([^)]+)\) of user', 'crash'), (r'Out of memory: Killed process \d+ \(([^)]+)\)', 'oom'),
           (r'^Failed to start (.+?)\.?$', 'unit_failed'), (r"Failed with result '", 'unit_failed'),
           (r'authentication failure', 'wrong_password'), (r'^(Failed password|Invalid user|Connection closed by invalid user)', 'ssh_knock'),
           (r'usb [\d.-]+: Product: (.+)$', 'usb_in'), (r'usb [\d.-]+: USB disconnect', 'usb_out')]

    def journal_line(self, m):
        msg, unit, who = m.get('MESSAGE'), m.get('UNIT') or m.get('_SYSTEMD_UNIT') or '', m.get('SYSLOG_IDENTIFIER', '')
        if not isinstance(msg, str): return
        if who == 'sudo' and 'COMMAND=' in msg: return self._say('sudo', 1800)
        for rx, kind in self.PAT:
            h = re.search(rx, msg)
            if not h: continue
            if kind == 'ssh_knock' and 'sshd' not in who: return
            name = h.group(1) if h.groups() and kind not in ('ssh_knock',) else ''
            if kind == 'unit_failed':
                name = re.sub(r'\.(service|timer|mount|socket|scope)$', '', unit or name)
                if not name or re.search(r'@|\d{4,}|systemma', name): return
            if kind == 'usb_in' and re.search(r'hub|host controller', name, re.I): return
            return self._say(kind, 600, name, app=friendly(name) if name else None)

    def follow_journal(self):
        if not shutil.which('journalctl'): return
        while True:
            try:
                p = subprocess.Popen(['journalctl', '-f', '-n0', '-o', 'json', '--output-fields=MESSAGE,UNIT,_SYSTEMD_UNIT,SYSLOG_IDENTIFIER'], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, errors='replace')
                for line in p.stdout:
                    try: self.journal_line(json.loads(line))
                    except (ValueError, TypeError, AttributeError): pass
                p.wait()
            except OSError: return
            time.sleep(30)

    def prime(self):
        """The first readings, so that nobody is told the memory is zero percent full. Busy is a difference, so it takes two."""
        try:
            with self.lock: self.fast(); self.slow()
            time.sleep(.2)
            with self.lock: self.fast()
        except Exception: traceback.print_exc()

    def run(self, listeners):
        last = 0
        threading.Thread(target=self.follow_journal, daemon=True).start()
        while True:
            live = listeners(); time.sleep(.5 if live else 2)
            try:
                with self.lock:
                    self.fast()
                    if time.monotonic() - last > (3 if live else 6): last = time.monotonic(); self.slow()
            except Exception:      # one odd reading must not take the station off the air
                traceback.print_exc(); time.sleep(5)
