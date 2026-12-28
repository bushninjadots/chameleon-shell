import itertools, json, os, re, tempfile, threading, time, unittest
from unittest import mock
from systemma_fm import machine, writer
from systemma_fm.machine import Machine

def tree(files):
    d = tempfile.mkdtemp()
    for p, t in files.items(): os.makedirs(os.path.dirname(f'{d}/{p}'), exist_ok=True); open(f'{d}/{p}', 'w').write(t)
    return d

class Clock:
    def __init__(s): s.t = 1000.
    def __call__(s): return s.t

class Radio(unittest.TestCase):
    def rig(self, files):
        d = tree(files); got = []; m = Machine(lambda k, v: got.append((k, v)), d); c = Clock(); p = mock.patch.object(machine.time, 'monotonic', c); p.start(); self.addCleanup(p.stop); m.wall = None
        return d, m, got, c
    def put(self, d, p, t): open(f'{d}/{p}', 'w').write(t)
    def run_for(self, m, c, secs, step=1, slow=False):
        for _ in range(int(secs / step)): c.t += step; m.wall = None; m.fast(); slow and m.slow()

    def test_heat_and_cooling(self):
        f = 'sys/class/hwmon/hwmon2/'; d, m, got, c = self.rig({f + 'name': 'k10temp\n', f + 'temp1_input': '45000\n', f + 'temp1_label': 'Tctl\n', 'proc/stat': 'cpu 1 0 0 9 0 0 0 0\n'})
        self.run_for(m, c, 5); self.assertEqual(m.state['temp'], 45); self.assertEqual(got, [])
        self.put(d, f + 'temp1_input', '91000'); self.run_for(m, c, 10); self.assertEqual([g[1]['limit'] for g in got], [90])
        self.put(d, f + 'temp1_input', '50000'); self.run_for(m, c, 20); self.assertEqual(got[-1], ('cooled', dict(temp=50, was=91)))

    def test_cpu_share(self):
        d, m, got, c = self.rig({'proc/stat': 'cpu 0 0 0 100 0 0 0 0\ncpu0 0 0 0 100 0 0 0 0\n'}); m.fast(); c.t += 1
        self.put(d, 'proc/stat', 'cpu 75 0 0 125 0 0 0 0\ncpu0 75 0 0 125 0 0 0 0\n'); m.fast(); self.assertAlmostEqual(m.state['cpu'], .75); self.assertEqual(m.state['cores'], [.75])

    def test_battery(self):
        f = 'sys/class/power_supply/BAT0/'; d, m, got, c = self.rig({f + 'type': 'Battery', f + 'capacity': '60', f + 'status': 'Charging'}); m._power()
        self.put(d, f + 'status', 'Discharging'); m._power(); self.put(d, f + 'capacity', '6')
        for _ in range(3): c.t += 2; m._power()
        self.assertEqual([g[0] for g in got], ['unplugged', 'battery_low', 'alert_battery'])

    def test_download_start_and_end(self):
        L = 'h\nh\n eth0: {} 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0\n'; d, m, got, c = self.rig({'proc/net/dev': L.format(0)}); m.fast(); b = 0
        for _ in range(12): b += 40_000_000; self.put(d, 'proc/net/dev', L.format(b)); c.t += 1; m.wall = None; m.fast()
        self.run_for(m, c, 10); self.assertEqual([g[0] for g in got], ['rx_start', 'rx_end']); self.assertAlmostEqual(got[1][1]['bytes'], 4.8e8, delta=5e7)

    def test_build(self):
        def proc(pid, comm, ticks): return {f'proc/{pid}/stat': f'{pid} ({comm}) R 1 1 1 0 0 0 0 0 0 0 {ticks} 0 0 0 20 0 1 0 5 0 0\n', f'proc/{pid}/statm': '900 500 100 0 0 0 0\n'}
        d, m, got, c = self.rig(proc(50, 'bash', 1)); m.slow(); t = 0
        for _ in range(5): t += 600; c.t += 3; [(os.makedirs(os.path.dirname(f'{d}/{p}'), exist_ok=True), self.put(d, p, x)) for p, x in proc(60, 'rustc', t).items()]; m.slow()
        os.remove(f'{d}/proc/60/stat')
        for _ in range(5): c.t += 3; m.slow()
        self.assertEqual([g[0] for g in got], ['build_start', 'build_end']); self.assertEqual(got[0][1]['tool'], 'Rust')

    def test_journal(self):
        d, m, got, c = self.rig({}); J = lambda msg, **k: m.journal_line(dict(MESSAGE=msg, **k))
        J('Process 4123 (spotify) of user 1000 dumped core.'); J("cups.service: Failed with result 'exit-code'.", UNIT='cups.service'); J('bob : TTY=pts/0 ; PWD=/secret ; COMMAND=/usr/bin/thing', SYSLOG_IDENTIFIER='sudo')
        J('usb 1-2: Product: Yeti Stereo Microphone'); J('Failed password for root', SYSLOG_IDENTIFIER='sshd'); J([1, 2]); J('nothing here')
        self.assertEqual([g[0] for g in got], ['crash', 'unit_failed', 'sudo', 'usb_in', 'ssh_knock']); self.assertNotIn('secret', json.dumps(got))

    def test_every_line_can_be_spoken(self):
        W = writer.Writer(); d = dict(temp=71, was=91, limit=70, cpu=93, top='Firefox', mem=91, swap=60, rate=3.8e7, bytes=1.2e9, app='Spotify', battery=18, pct=98, free=4.1e9, name='home drive', mount='/home', slept=30000, hour=3, secs=192, peak=91, tool='Rust')
        for kind, group in writer.EVENTS.items():
            for alt in (d, {**d, 'top': None, 'tool': None, 'peak': None}):
                for _ in range(max(len(g[2]) for g in group)):
                    for it in W.event(kind, alt): self.clean(it)
        s = dict(cpu=.05, cores=[.01, .3], temp=47, mem=.4, swap=.2, rx=2e6, tx=1000, read=0, write=0, fan=1200, gpu=.2, battery=80, plugged=True, building=False, procs=312, zombies=2, uptime=200000, top='Firefox', refused=212, born=11873, asleep=290)
        bare = {**s, 'temp': None, 'fan': None, 'gpu': None, 'battery': None, 'top': None, 'zombies': 0, 'swap': 0, 'refused': 0}
        for h, st, disks in itertools.product(('colonel', 'gail', 'null'), (s, bare), ([dict(mount='/', used=.7, free=9e10)], [])):
            for _ in range(60): self.clean(W.idle(h, st, disks))
    def clean(self, it):
        for x in (it['text'], it['fact']): self.assertNotRegex(x, r'[{}]|None|  '); self.assertTrue(x)
        self.assertNotRegex(it['text'], r'\d', it)

    def test_sleep_is_told_in_hours(self):
        for it in writer.Writer().event('woke', dict(slept=30600)): self.assertIn('eight hours', it['text'].lower())

    def test_words(self):
        for n, w in {0: 'zero', 21: 'twenty-one', 212: 'two hundred and twelve', 12000: 'twelve thousand', 1005: 'one thousand and five'}.items(): self.assertEqual(writer.words(n), w)
        self.assertEqual(writer.clock(time.strptime('02:56', '%H:%M')), 'four minutes to three'); self.assertEqual(writer.clock(time.strptime('00:00', '%H:%M')), 'midnight')

    def test_other_sites_are_refused(self):
        import http.client
        from systemma_fm.server import Station, handler
        from http.server import ThreadingHTTPServer
        d = tempfile.mkdtemp(); st = Station(d, d, d + '/s/log.json'); st.machine.fast(); st.machine.slow(); s = ThreadingHTTPServer(('127.0.0.1', 0), None); port = s.server_port; s.RequestHandlerClass = handler(st, port); threading.Thread(target=s.serve_forever, daemon=True).start(); self.addCleanup(s.shutdown)
        def get(path, **h): c = http.client.HTTPConnection('127.0.0.1', port); c.request('GET', path, headers=h); r = c.getresponse(); return r.status, r.read()
        self.assertEqual(get('/api/next/gail')[0], 200); self.assertEqual(get('/api/hello', Host='evil.example')[0], 403); self.assertEqual(get('/api/hello', **{'Sec-Fetch-Site': 'cross-site'})[0], 403)
        self.assertEqual(get('/../server.py')[0], 404); self.assertEqual(get('/api/voice/1.wav')[0], 404); self.assertEqual(get('/api/record/first')[0], 404)

    def test_cut_names_and_firefox_tabs(self):
        self.assertEqual(machine.friendly('telegram-deskto'), 'Telegram'); self.assertIn('telegram-deskto', machine.APPS)
        self.assertEqual(machine.program('Isolated Web Co'), 'firefox'); self.assertEqual(machine.friendly(machine.program('.spotify-wrappe')), 'Spotify')

    def station(self):
        from systemma_fm.server import Station
        d = tempfile.mkdtemp(); return d, Station(d, d, d + '/s/log.json')

    def test_old_news(self):
        d, st = self.station(); st.happened('hour', dict(hour=2)); st.happened('app_open', dict(app='Steam')); st.happened('crash', dict(app='Spotify'))
        self.assertEqual([i['kind'] for i in st.log], ['app_open', 'crash'])
        for i in st.queue['colonel']: i['ts'] -= 7200
        it = st.next('colonel'); self.assertEqual(it['kind'], 'crash'); self.assertTrue(it['text'].startswith('From the ledger')); self.assertEqual(st.next('colonel')['kind'], 'idle')

    def test_song_ids_survive_a_new_song(self):
        d, st = self.station(); open(d + '/m.mp3', 'w').close(); st.library.scan(); a = st.library.pick(); open(d + '/a.mp3', 'w').close(); st.library.scan()
        self.assertEqual(st.library.info(a['id'])['title'], 'm'); self.assertEqual({st.library.pick()['title'] for _ in range(4)}, {'a', 'm'})

    def test_busy_station(self):
        d, st = self.station(); st.machine.fast(); st.machine.slow(); bad = []
        def go(f):
            try: [f() for _ in range(150)]
            except Exception as e: bad.append(repr(e))
        def sense():
            with st.machine.lock: st.machine.fast()
        ts = [threading.Thread(target=go, args=(f,)) for f in (lambda: st.happened('sudo', {}), lambda: json.dumps(st.snapshot()), lambda: st.next('gail'), lambda: st.next('null'), sense)]
        [t.start() for t in ts]; [t.join() for t in ts]; self.assertEqual(bad, [])

    S = dict(cpu=.93, cores=[.9], temp=84, mem=.91, swap=.1, rx=3e7, tx=1000, read=0, write=0, fan=2412, gpu=None, battery=None, plugged=None, building=False, procs=312, zombies=2, uptime=200000, top='Blender', refused=2, born=9, asleep=290, hungry=['Firefox', 4.2e9])
    DISKS = [dict(mount='/', used=.7, free=9e10), dict(mount='/home', used=.82, free=6e10)]

    def test_phone_answers_are_true(self):
        from systemma_fm import phone
        now = time.time(); log = [dict(ts=now - 7200, host='colonel', kind='crash', fact='Spotify crashed'), dict(ts=now - 3600, host='gail', kind='build_end', fact='build finished, 3m 12s, peak 91°C')]
        A = lambda q, **k: phone.answer(q, {**self.S, **k}, self.DISKS, log)
        for q, want in {'Why is my computer so slow?': 'mostly with Blender', 'why is the fan so loud': 'two thousand four hundred', 'is it too hot?': 'eighty-four', "what's eating my memory": 'Firefox, with four gigabytes', 'How much disk space do I have?': 'home drive is eighty-two percent', 'how is the battery': 'no battery',
                        'did anything weird happen today?': 'Spotify crashed', 'what crashed': 'Spotify crashed', 'how long has it been on': 'two days', 'What is my computer doing?': 'Blender', 'is something downloading': 'thirty megabytes'}.items(): self.assertIn(want, A(q), q); self.assertNotRegex(A(q), r'\d')
        self.assertNotIn('build', A('what crashed')); self.assertIn("isn't the machine", A('why so slow', cpu=.04, mem=.3, temp=40)); self.assertIn('ninety-one percent', A('why so slow', cpu=.04))
        for q in ('Who are you?', 'Tell me a joke', "What's the weather like outside?", 'What are you doing?'): self.assertIsNone(A(q), q)

    def test_model_cannot_bring_its_own_numbers(self):
        from systemma_fm.phone import clean
        self.assertIsNone(clean('It is 72 degrees.', 'temperature 84 C')); self.assertEqual(clean('*sighs* It is 84 degrees (static). "Go."', 'temperature 84 C'), 'It is eighty-four degrees. Go.')
        self.assertEqual(clean('This is 91.4. Hush.', 'on 91.4'), 'This is ninety-one point four. Hush.')
        self.assertIn('twenty minutes past four', clean('At 16:20 — quiet.', 'time 16:20'))

    def test_every_show_can_be_spoken(self):
        from systemma_fm import shows
        W = writer.Writer(); bare = {**self.S, 'top': None, 'hungry': None, 'zombies': 0, 'temp': None, 'fan': None}
        for h in shows.DJ:
            for st in (self.S, bare):
                kinds = set()
                for _ in range(120): it = W.show(h, st, self.DISKS); kinds.add(it['kind']); self.clean({**it, 'text': it['text']})
                self.assertGreaterEqual(len(kinds), 3)
        for h in shows.WHO: self.assertTrue(shows.OPEN[h] and shows.CLOSE[h] and shows.DUNNO[h])

    def desk(self, items, brain=None):
        from systemma_fm.newsroom import Desk
        d = tempfile.mkdtemp(); p = d + '/news.json'
        with open(p, 'w') as f: json.dump({'show': {'items': items}}, f)
        return Desk(brain, p)
    NEWS = [dict(id=str(i), title=t, text='', more=m, list=l, url='', at=time.time() - i * 3600, source=s, kind=k, **{'from': s}) for i, (s, k, t, m, l) in enumerate([
        ('Arch Linux', 'news', 'The kernel moves', 'The new kernel is out. It needs a restart.', []), ('Bee Quest', 'game', 'Northern Patch, 1.4', '', ['Bows reload faster', 'Boats float', 'Bees hum', 'New hats']),
        ('City Paper', 'news', 'Two killed in a fire', 'A fire broke out at night.', []), ('Desk Tinkerer', 'youtube', 'A clock on "water"', 'It keeps time.', []), ('@ana', 'social', 'My @kitchen is wet…', '', [])])]

    def test_the_news_show(self):
        from systemma_fm import newsroom, shows, voice
        ad, ident = (lambda: dict(kind='advert')), (lambda: dict(kind='ident'))
        for turn in range(30):
            D = self.desk(self.NEWS); got = [D.next(ad, ident) for _ in range(12)]; tales = [g for g in got if g['kind'] == 'story']; kinds = {g['kind'] for g in got}
            self.assertEqual(got[0]['kind'], 'talk'); self.assertIn('kernel moves', got[0]['text']); self.assertEqual(kinds, {'talk', 'story', 'advert', 'ident'})
            self.assertEqual(sorted(t['fact'] for t in tales[:5]), sorted(newsroom.spoken(i['source']) for i in self.NEWS)); self.assertTrue(any(tales[5]['text'].startswith(a) for a in newsroom.AGAIN))
            for g in got:
                if 'parts' not in g: continue
                self.assertEqual(g['text'], ' '.join(t for _, t in g['parts'])); self.assertNotRegex(g['text'], r'[{}@"…]|None|  |\.\.'); self.assertTrue(all(t for _, t in g['parts'])); self.assertNotIn(g['kind'], voice.KEEP)
            sad = next(t['text'] for t in tales if 'killed' in t['text'])      # nobody jokes about this one
            self.assertFalse([x for x in newsroom.REACT + [c[0][1] for c in newsroom.CHAT] if x in sad])
        self.assertIn('What changed. Bows reload faster. Boats float.', next(t['text'] for t in tales if 'Northern' in t['text']))
        for h in ('max',): self.assertTrue(shows.OPEN[h] and shows.CLOSE[h] and shows.DUNNO[h] and shows.SELF[h] and shows.WHO[h] and writer.VOICE[h])

    def test_no_news_at_all(self):
        from systemma_fm.newsroom import Desk, EMPTY
        for D in (self.desk([]), Desk(None, '/nonexistent/news.json'), self.desk([1, {}, {'id': 1, 'title': 'x'}])):
            got = [D.next(lambda: dict(kind='advert'), None) for _ in range(6)]; self.assertIn(got[0]['text'], EMPTY); self.assertIn('Follow something', D.answer("what's in the news"))

    def test_the_desk_answers_the_phone(self):
        D = self.desk(self.NEWS); self.assertIn('The kernel moves', D.answer("What's in the news?")); self.assertIsNone(D.answer('tell me more')); self.assertIsNone(D.answer('Why is my computer slow?'))
        while not D.last: D.next(None, None)
        self.assertIn('It needs a restart', D.answer('Tell me more about that'))

    def test_breaking_news(self):
        d, st = self.station(); heard = []; st.tell = lambda name, it: heard.append((name, it))
        for bad in (None, [], 'x', [1, {}, {'title': ''}, {'title': '…'}]): st.flash(bad)
        self.assertEqual(heard, [])
        for _ in range(12):
            st.flash([{k: i[k] for k in ('id', 'kind', 'source', 'title', 'list')} for i in self.NEWS[1:3]] + [dict(kind='updates', source='System updates', title='2 updates waiting', say='There are 2 system updates waiting. The big one is the kernel.')], 'dub')
            name, it = heard.pop(); self.assertEqual((name, it['host'], it['kind']), ('flash', 'max', 'breaking')); self.assertIn('The big one is the kernel.', it['text']); self.assertIn('Mama Cache', it['text']); self.assertIn('Northern Patch', it['text']); self.assertNotRegex(it['text'], r'[{}]|None|  ')
        self.assertIn(self.NEWS[1]['id'], st.desk.told)      # his own show does not tell it again
        st.flash([dict(title='X marks the spot')], 'max'); self.assertNotIn('Max Buffer, ', heard[-1][1]['text'].split('spot')[1])

    def test_a_shorter_story_keeps_to_the_facts(self):
        from types import SimpleNamespace as NS
        from systemma_fm.newsroom import faithful
        item = 'Firefox 147 is out. Mozilla says that Firefox 147 opens pages 20% faster on Linux, and that tabs can be grouped by colour.'
        self.assertTrue(faithful('Mozilla has a new Firefox. It opens pages 20% faster on Linux, and you can group your tabs by colour.', item))
        for bad in ('Mozilla has a new Firefox. It opens pages 30% faster on Linux and groups your tabs.', 'Mozilla and Google have a new browser that opens pages faster on Linux.', 'Mozilla says "it is fast" about the new Firefox for Linux users today.', 'Faster.', ''): self.assertFalse(faithful(bad, item), bad)
        long = dict(self.NEWS[0], more='The kernel team moved to a new building. ' * 12); says = ['The kernel team moved to 9 buildings, all of them new.', '<think>hm</think>The kernel team has moved to a new building, and that is the news.']
        D = self.desk([long], NS(available=lambda: True, ask=lambda *a: says.pop(0))); D.prepare(); end = time.time() + 5
        while D.busy and time.time() < end: time.sleep(.01)
        self.assertEqual(' '.join(D.body(long)), 'The kernel team has moved to a new building, and that is the news.')
        self.assertLess(len(' '.join(self.desk([long]).body(long)).split()), 95)      # without the model, its first sentences

    def test_adverts(self):
        from systemma_fm import adverts
        ads = adverts.load('/nonexistent'); self.assertGreater(len(ads), 55); self.assertEqual(len({a[0] for a in ads}), len(ads))
        for name, music, lines in ads:
            self.assertIn(music, adverts.MUSIC)
            for v, t, s in lines: self.assertNotRegex(t, r'\d|  ', name); self.assertTrue(v in adverts.CAST and (s is None or s in adverts.SOUNDS))
        with open(os.path.join(os.path.dirname(adverts.__file__), 'adverts.txt'), encoding='utf-8') as f: src = f.read()       # nothing misspelt and silently skipped
        real = [l.strip() for l in src.splitlines() if l.strip() and l[0] != '#']
        self.assertEqual(sum(l[0] not in '=*' for l in real), sum(len(a[2]) for a in ads)); self.assertEqual(sum(l[0] == '*' for l in real), sum(s is not None for a in ads for *_, s in a[2]))
        self.assertTrue(all(l.partition('|')[2].strip() in adverts.MUSIC for l in real if l[0] == '='))
        self.assertEqual(adverts.parse('hello\n== Mine | polka\nnobody: hi\n*moo\ndad: Buy it.'), [('Mine', 'sunny', [('dad', 'Buy it.', None)])])
        b = adverts.Bag(ads); self.assertEqual(len({b.draw()[0] for _ in ads}), len(ads))

    def test_repeated_lines_are_spoken_once(self):
        from systemma_fm import voice
        with tempfile.TemporaryDirectory() as d:
            V = voice.Voice(d, os.path.join(d, 'shelf')); ad = dict(id=1, host='hop', kind='advert', text='Buy.', parts=[['dad', 'Buy.']], music='rock', sounds=[None], name='X')
            f = V._shelf(ad); self.assertIsNone(V._fetch(f)); V._store(f, b'RIFFdata', [1.0]); self.assertEqual(V.wav(ad), b'RIFFdata'); self.assertEqual(ad['cues'], [1.0])     # no model in this folder, so it can only come from the shelf
            self.assertEqual(V._shelf({**ad, 'id': 2, 'host': 'dub'}), f); self.assertNotEqual(V._shelf({**ad, 'text': 'Sell.'}), f); self.assertIsNone(V._shelf({**ad, 'kind': 'idle'}))
            old, voice.SHELF = voice.SHELF, 20
            try:
                for i in range(6): V._store(os.path.join(V.shelf, str(i)), b'RIFFdata', [])
            finally: voice.SHELF = old
            self.assertLessEqual(len([x for x in os.listdir(V.shelf) if x.endswith('.wav')]), 2)

    def test_adverts_and_jingles_come_recorded(self):      # if this fails, run make_spoken.py
        from systemma_fm import adverts, shows, voice
        W = writer.Writer(); W.bag = adverts.Bag(adverts.load('/nonexistent')); its = [W.advert('gail') for _ in W.bag.ads] + [dict(host=h, kind='ident', text=t) for h in shows.IDENT for t in shows.IDENT[h]]
        for it in its:
            got = voice.Voice('/x', '/x')._fetch('/x/' + voice.Voice.tag(it)); self.assertTrue(got, it['text'][:60])
            if it['kind'] == 'advert': self.assertEqual(len(got[1]), len(it['parts']))

    def test_adverts_come_in_breaks(self):
        W = writer.Writer(); run, runs = 0, []
        for _ in range(200):
            it = W.show('dub', self.S, self.DISKS)
            if it['kind'] == 'advert':
                run += 1; self.assertEqual(len(it['parts']), len(it['sounds']))
                if not it['more']: runs.append(run); run = 0
            else: self.assertEqual(run, 0)
        self.assertEqual(set(runs), {2, 3})

    def remote(self, script):
        """A remote control with a stand-in for the player."""
        import socket, stat, sys
        from types import SimpleNamespace as NS
        from systemma_fm.remote import Remote
        d = tempfile.mkdtemp(); os.makedirs(d + '/node/bin'); n = d + '/node/bin/node'
        with open(n, 'w') as f: f.write(f'#!{sys.executable}\nimport json, sys\nif sys.argv[1] == "-p": print(22); sys.exit()\n{script}')
        os.chmod(n, 0o700); lib = NS(files=['a']); ph = NS(ears=NS(available=lambda: True))
        st = NS(state_file=d + '/state/log.json', library=lib, phone=ph, log=[dict(id=1, at='10:00', ts=1, host='gail', text='x', fact='y', secret=1)], lock=threading.Lock(), test_alert=lambda: {})
        r = Remote(st, 1, d + '/r.sock', d + '/node'); self.addCleanup(r.close); self.assertEqual(stat.S_IMODE(os.stat(d + '/r.sock').st_mode), 0o600)
        def join():
            c = socket.socket(socket.AF_UNIX); c.settimeout(10); c.connect(d + '/r.sock'); self.addCleanup(c.close); f = c.makefile('rb'); self.addCleanup(f.close)
            def until(ok):
                for l in f:
                    m = json.loads(l)
                    if ok(m): return m
            return lambda **m: c.sendall(json.dumps(m).encode() + b'\n'), until, c
        return r, join, d

    ECHO = """for l in sys.stdin:
    m = json.loads(l)
    print(json.dumps({'state': {'f': m.get('f', 88.1), 'records': m.get('records', False), 'met': ['gail'], 'got': m}}), flush=True)
"""
    def test_remote_control(self):
        r, join, d = self.remote(self.ECHO); say, until, c = join(); self.assertFalse(until(lambda m: 'state' in m)['state']['on'])
        c.sendall(b'nonsense\n[1]\n{"do":"rm"}\n{"do":"tune","f":"x"}\n')      # none of which may break anything
        say(do='tune', f=500); self.assertEqual(until(lambda m: 'state' in m)['state']['f'], 109)      # off: remembered, held to the dial
        say(do='step', d=1); self.assertEqual(until(lambda m: 'state' in m)['state']['f'], 88.1); say(do='tune', f=94.7); until(lambda m: m['state']['f'] == 94.7)
        say(do='on'); self.assertEqual(until(lambda m: m.get('state', {}).get('got', {}).get('do') == 'set')['state']['f'], 94.7)
        say(do='ask', q='why?'); s = until(lambda m: m.get('state', {}).get('got', {}).get('do') == 'ask')['state']; self.assertEqual((s['got']['q'], s['on'], s['starting']), ('why?', True, False))
        other, seen, _ = join(); other(do='log'); self.assertEqual(seen(lambda m: 'log' in m)['log'][0], dict(id=1, at='10:00', ts=1, host='gail', text='x', fact='y'))
        other(do='hello'); h = seen(lambda m: 'hello' in m)['hello']; self.assertGreaterEqual(h['version'], 8); self.assertEqual([s['f'] for s in h['stations']], [88.1, 91.4, 94.7, 96.4, 98.0, 101.3, 104.4, 107.5]); self.assertEqual(set(h['faces']['hosts']), {s['id'] for s in h['stations']} | {'null'})
        self.assertTrue(all(len(p) == h['faces']['w'] * h['faces']['h'] for f in h['faces']['hosts'].values() for p in f))
        p = r.p; other(do='toggle'); self.assertFalse(until(lambda m: 'state' in m and not m['state']['on'])['state']['error']); p.wait(5); self.assertIsNone(r.p)
        with open(d + '/state/remote.json') as f: self.assertEqual(json.load(f)['met'], ['gail'])

    def test_breaking_news_only_while_it_plays(self):
        r, join, d = self.remote(self.ECHO); got = []; r.st.flash = lambda *a: got.append(a); say, until, c = join(); say(do='breaking', items=[1]); say(do='log'); until(lambda m: 'log' in m); self.assertEqual(got, [])
        say(do='on'); until(lambda m: m.get('state', {}).get('on')); say(do='breaking', items=[1]); say(do='log'); until(lambda m: 'log' in m); self.assertEqual(got[0][0], [1])

    def test_the_first_answer_has_real_readings(self):
        m = machine.Machine(lambda *a: None); m.prime(); self.assertGreater(m.state['mem'], 0); self.assertGreater(m.state['procs'], 0)

    def test_it_leaves_when_nobody_listens(self):
        r, join, d = self.remote(self.ECHO); say, until, c = join(); until(lambda m: 'state' in m); here = lambda: os.path.exists(d + '/r.sock')
        say(do='watch', v=True); say(do='log'); until(lambda m: 'log' in m); self.assertFalse(r.leave(0))      # a panel is open
        say(do='watch', v=False); say(do='on'); until(lambda m: m.get('state', {}).get('on')); self.assertFalse(r.leave(0))      # it plays
        say(do='off'); until(lambda m: 'state' in m and not m['state']['on']); self.assertFalse(r.leave(60)); self.assertTrue(here())      # someone was here a moment ago
        self.assertTrue(r.leave(0)); self.assertFalse(here())      # a bar button alone does not keep it

    def test_the_transmitter_stops_by_itself(self):
        from types import SimpleNamespace as NS
        from systemma_fm import server
        saved = []; st = NS(clients={1}, start=lambda: None, save=lambda: saved.append(1), phone=NS(brain=NS(tidy=lambda force: None)))
        t = threading.Thread(target=server.serve, args=(st, 0), kwargs=dict(rest=.2), daemon=True); t.start(); t.join(1); self.assertTrue(t.is_alive())      # a browser is listening
        st.clients.clear(); t.join(5); self.assertFalse(t.is_alive()); self.assertEqual(saved, [1])

    def test_played_notes_are_unplugged(self):      # parts left in place are worked out for ever: the sound breaks up after some minutes
        import shutil, subprocess
        node = shutil.which('node')
        if not node: self.skipTest('needs node')
        got = json.loads(subprocess.run([node, os.path.join(os.path.dirname(__file__), 'band_check.mjs')], capture_output=True, text=True, check=True).stdout)
        self.assertEqual((got['left'], got['bent']), (0, 0)); self.assertLess(max(got['most'][5:]), 2 * max(got['most'][1:5]) + 100)

    def test_the_sound_goes_first(self):
        from systemma_fm import remote
        root = tree({'7/task/7/comm': 'node-MainThread\n', '7/task/8/comm': 'pw_out\n', '7/task/9/comm': 'worker\n'})
        with mock.patch.object(remote.os, 'sched_setscheduler') as rt, mock.patch.object(remote.os, 'setpriority') as pri, mock.patch.object(remote.os, 'getpriority', side_effect=lambda w, t: 16 if t == 7 else 0):
            remote.put_first(7, root); self.assertEqual([c.args[0] for c in rt.call_args_list], [8]); self.assertEqual([c.args[1:] for c in pri.call_args_list], [(7, 0)])
            rt.side_effect = PermissionError; remote.put_first(7, root); self.assertIn((8, -10), [c.args[1:] for c in pri.call_args_list]); remote.put_first(99, root)

    def test_remote_when_the_sound_breaks(self):
        r, join, d = self.remote('sys.exit(1)'); say, until, _ = join(); say(do='on')
        self.assertIn('speakers', until(lambda m: m.get('state', {}).get('error'))['state']['error']); self.assertFalse(r.on)
        r.find_node = lambda: None; say(do='on'); self.assertIn('Node', until(lambda m: 'Node' in m.get('state', {}).get('error', ''))['state']['error'])

if __name__ == '__main__': unittest.main()
