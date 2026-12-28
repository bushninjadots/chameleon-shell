"""Phone-ins. The caller's words are recognised on this computer, and the answer is worked out from real readings.

Questions about the machine are answered by plain code, so they cannot be made up. Anything else goes to a small
AI model on this computer, if it is installed, which is only allowed to use the numbers it was given.
"""
import json, os, random, re, secrets, socket, subprocess, threading, time, traceback, urllib.request
from . import shows
from .writer import clock, size, span, words

OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def pct(x): return words(round(x * 100)) + ' percent'


class Ears:
    def __init__(self, folder): self.dir, self.r, self.lock, self.last = os.path.join(folder, 'ears'), None, threading.Lock(), 0
    def available(self): return os.path.exists(os.path.join(self.dir, 'tokens.txt'))
    def hear(self, pcm):
        """16 kHz, 16-bit, one channel."""
        import numpy as np, sherpa_onnx
        with self.lock:
            f = lambda n: os.path.join(self.dir, n)
            if not self.r: self.r = sherpa_onnx.OfflineRecognizer.from_moonshine(preprocessor=f('preprocess.onnx'), encoder=f('encode.int8.onnx'), uncached_decoder=f('uncached_decode.int8.onnx'), cached_decoder=f('cached_decode.int8.onnx'), tokens=f('tokens.txt'), num_threads=2)
            self.last = time.monotonic(); x = np.frombuffer(pcm[:len(pcm) // 2 * 2], dtype='<i2').astype('float32') / 32768
            if len(x) < 4000 or float(np.abs(x).max()) < .01: return ''
            s = self.r.create_stream(); s.accept_waveform(16000, x / max(.05, float(np.abs(x).max())) * .8); self.r.decode_stream(s); return s.result.text.strip()
    def tidy(self):
        with self.lock:
            if self.r and time.monotonic() - self.last > 300: self.r = None


class Brain:
    """llama.cpp with a small model, started for a call and stopped five minutes after the last one. Or any OpenAI-style server you name."""
    def __init__(self, folder, cfg):
        self.exe, self.model = os.path.join(folder, 'llama', 'llama-server'), os.path.join(folder, 'brain.gguf')
        self.cfg, self.p, self.lock, self.last, self.key = cfg or {}, None, threading.Lock(), 0, secrets.token_hex(16)
    def available(self): return bool(self.cfg.get('url')) or (os.path.exists(self.exe) and os.path.exists(self.model))
    def _up(self):
        if self.cfg.get('url'): return self.cfg['url'].rstrip('/')
        if self.p is None or self.p.poll() is not None:
            with socket.socket() as s: s.bind(('127.0.0.1', 0)); self.port = s.getsockname()[1]
            self.p = subprocess.Popen(['nice', '-n', '15', self.exe, '-m', self.model, '--host', '127.0.0.1', '--port', str(self.port), '-c', '3072', '-np', '1', '-t', str(max(1, min(8, (os.cpu_count() or 2) // 2)))],
                                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env={**os.environ, 'LLAMA_API_KEY': self.key})
        for _ in range(600):      # the first load can be slow, from a slow disk
            if self.p.poll() is not None: raise RuntimeError('the AI model did not start')
            try: OPENER.open(f'http://127.0.0.1:{self.port}/health', timeout=2).close(); break
            except OSError: time.sleep(.25)
        return f'http://127.0.0.1:{self.port}/v1'
    def ask(self, system, turns, most=110):
        with self.lock:
            self.last = time.monotonic(); url = self._up()
            body = dict(messages=[dict(role='system', content=system), *turns], max_tokens=most, temperature=.7 if most == 110 else .3)
            if self.cfg.get('model'): body['model'] = self.cfg['model']
            q = urllib.request.Request(url + '/chat/completions', json.dumps(body).encode(), {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + (self.cfg.get('key') or self.key)})
            with OPENER.open(q, timeout=90) as r: out = json.load(r)['choices'][0]['message']['content']
            self.last = time.monotonic(); return out
    def tidy(self, force=False):
        with self.lock:
            if self.p and (force or time.monotonic() - self.last > 300): self.p.terminate(); self.p.wait(10); self.p = None


def answer(q, s, disks, log):
    """A true answer to a question about the machine, or None."""
    q = q.lower(); has = lambda rx: re.search(rx, q); cpu, mem, temp, top = s['cpu'], s['mem'], s['temp'], s['top']
    hungry = s.get('hungry'); full = max(disks, key=lambda d: d['used'], default=None)
    dn = lambda d: 'home drive' if d['mount'].startswith('/home') else 'main drive' if d['mount'] == '/' else 'drive at ' + d['mount'].strip('/').replace('/', ' ')
    heat = f"The processor is at {words(temp)} degrees" if temp is not None else ''
    if has(r'\b(slow|slowly|sluggish|lag|laggy|lagging|freez\w*|stutter\w*|hang\w*|stuck)\b'):
        why = []
        if s['building']: why.append("somebody's building software, and it's using every core it can get")
        elif cpu > .6: why.append(f"the processor is {pct(cpu)} busy" + (f", mostly with {top}" if top else ''))
        if mem > .85: why.append(f"memory is {pct(mem)} full" + (f", and {hungry[0]} is holding {size(hungry[1])} of it" if hungry else ''))
        if s['swap'] > .4: why.append("it's run out of memory and is using the disk instead, which is slow")
        if temp and temp >= 90: why.append(f"it's at {words(temp)} degrees, and it may be slowing itself down to stay cool")
        if full and full['used'] > .95: why.append(f"the {dn(full)} is {pct(full['used'])} full")
        if why: return 'Slow, because ' + '. And '.join(why) + '.'
        return f"It isn't the machine. The processor is only {pct(cpu)} busy, and memory is {pct(mem)} full. I'd look at the program itself, or the network."
    if has(r'\b(fan|fans|noise|noisy|loud)\b'):
        return (f"The fan is turning {words(round(s['fan'], -2))} times a minute. " if s['fan'] else "I can't see the fan from here. ") + (heat + (f", and {top} is doing most of the work." if top else '.') if heat else f"The processor is {pct(cpu)} busy.")
    if has(r'\b(hot|heat|warm|temperature|temp|degrees|cool|cold)\b') and not has(r'weather|outside'):
        if temp is None: return "I can't see a heat sensor on this machine."
        return heat + '. ' + ('That is cool.' if temp < 50 else 'That is normal.' if temp < 75 else "That's hot, but normal for hard work." if temp < 90 else "That is too hot. Check the fans and the vents.") + (f" The one warming it up is {top}." if top and temp > 60 else '')
    if has(r'\b(memory|ram|swap)\b'): return f"Memory is {pct(mem)} full." + (f" The biggest share is {hungry[0]}, with {size(hungry[1])}." if hungry else '')
    if has(r'\b(disk|disks|drive|drives|space|storage|full)\b'): return ' '.join(f"The {dn(d)} is {pct(d['used'])} full, with {size(d['free'])} left." for d in sorted(disks, key=lambda d: -d['used'])[:3]) or "I can't see any drives from here."
    if has(r'\b(battery|charge|charging|plugged)\b'): return f"The battery is at {words(s['battery'])} percent, and {'charging' if s['plugged'] else 'running down'}." if s['battery'] is not None else "There's no battery in this machine. It lives on the wall."
    if has(r'\b(internet|network|download|downloading|upload|uploading|wifi|wi-fi|bandwidth|online)\b'):
        r = lambda b: size(b) + ' a second' if b >= 1.5e6 else 'almost nothing' if b < 5e4 else 'a trickle'; return f"Coming in, {r(s['rx'])}. Going out, {r(s['tx'])}."
    if has(r'\bcrash\w*\b|\bdied?\b|\bfail\w*\b'): kinds = ('crash', 'oom', 'unit_failed'); what = 'Nothing has crashed that I know of.'
    elif has(r'\b(happen\w*|news|weird|strange|today|overnight|last night|while i was|miss|missed|going on)\b'): kinds = None; what = 'Nothing worth writing down.'
    else: kinds = ()
    if kinds != ():
        seen, out = set(), []
        for it in reversed(log):
            if time.time() - it['ts'] > 86400 or it['host'] == 'alert' and it['kind'] == 'test' or (kinds and it['kind'] not in kinds) or it['fact'] in seen: continue
            seen.add(it['fact']); out.append(f"At {clock(time.localtime(it['ts']))}, {spoken(it['fact'])}.")
            if len(out) == 3: break
        return ' '.join(reversed(out)) if out else what
    if has(r'\b(busy|busiest|running|working on|processor|cpu|doing|using)\b') and not has(r'\b(you|your|yourself)\b'):
        return f"The processor is {pct(cpu)} busy, with {words(s['procs'])} programs in the building." + (f" The one working hardest is {top}." if top else ' Nobody is working hard.')
    if has(r'\b(uptime|how long .*(on|up|awake|running)|restart\w*|reboot\w*)\b'): return f"It's been on for {span(s['uptime'])}."
    if has(r"\bwhat('s| is)? (the )?time\b|\btime is it\b"): return f"It's {clock()}."
    return None


def spoken(fact):
    fact = re.sub(r'(\d+)m (\d+)s', r'\1 minutes', fact); fact = re.sub(r'(\d+(?:\.\d+)?) GB', lambda m: size(float(m[1]) * 1e9), fact); fact = re.sub(r'(\d+) MB', lambda m: size(float(m[1]) * 1e6), fact)
    fact = fact.replace('/s', ' a second').replace('°C', ' degrees').replace('%', ' percent').replace('cpu', 'the processor'); fact = re.sub(r'(\d+)s\b', r'\1 seconds', fact); fact = re.sub(r'(\d+(?:\.\d+)?) h\b', r'\1 hours', fact)
    return re.sub(r'\d+(?:\.\d+)?', lambda m: words(float(m[0])), fact)


def facts(s, disks, log):
    f = [f"time {time.strftime('%H:%M, %A')}", f"processor {round(s['cpu']*100)}% busy" + (f", busiest program {s['top']}" if s['top'] else ''), 'software is being built' if s['building'] else '', f"temperature {s['temp']} C" if s['temp'] is not None else 'temperature unknown',
         f"memory {round(s['mem']*100)}% full" + (f", biggest user {s['hungry'][0]}" if s.get('hungry') else ''), *(f"drive {d['mount']} {round(d['used']*100)}% full" for d in disks[:3]), f"on for {span(s['uptime'])}", f"battery {s['battery']}%" if s['battery'] is not None else 'no battery']
    ev = [f"{time.strftime('%H:%M', time.localtime(i['ts']))} {i['fact']}" for i in list(log)[-5:] if time.time() - i['ts'] < 86400]
    return '. '.join(x for x in f if x) + '.' + (' Recent events: ' + '; '.join(ev) + '.' if ev else '')


def clean(text, allowed):
    """What the model said, made speakable. None if it brought numbers of its own."""
    t = re.sub(r'\([^)]*\)|\*[^*]*\*|\[[^\]]*\]', ' ', re.sub(r'(?s)<think>.*?(</think>|$)', '', text)); t = re.sub(r'[*_#`"“”]', '', t).replace('—', ', ').replace('–', ', ').replace('…', ' ... ')
    t = ''.join(c for c in t if c.isalnum() or c in " .,;:!?'’%-" or c == '\n'); t = re.sub(r' ([.,!?])', r'\1', re.sub(r'\s+', ' ', t)).strip(); ok = set(re.findall(r'\d+', allowed))
    if not t or any(n not in ok for n in re.findall(r'\d+', t)): return None
    out = ''
    for b in re.findall(r'(?:[^.!?]|(?<=\d)\.(?=\d))+[.!?]+\s*|[^.!?]+$', t):
        if out and len((out + b).split()) > 60: break
        out += b
    out = re.sub(r'(\d{1,2}):(\d\d)', lambda m: clock(time.struct_time((2026, 1, 1, int(m[1]) % 24, int(m[2]) % 60, 0, 0, 1, 0))), out).replace('%', ' percent')
    out = re.sub(r'(\d+)\.(\d+)', lambda m: words(int(m[1])) + ' point ' + ' '.join(words(int(c)) for c in m[2]), out)
    return re.sub(r'\d+', lambda m: words(int(m[0])), out).strip()


class Phone:
    def __init__(self, folder, cfg): self.ears, self.brain, self.turns = Ears(folder), Brain(folder, cfg), {}
    def pick_up(self, host, q, s, disks, log, known=None):
        q = re.sub(r'\s+', ' ', q).strip()[:300]; when, turns = self.turns.get(host, (0, []))
        if time.monotonic() - when > 300: turns = []
        real = known or answer(q, s, disks, log); by = 'code'
        if real is None and self.brain.available():
            fx = facts(s, disks, log)
            sys = (f"You are {shows.WHO[host]}. A listener has phoned your radio show and you are live on air. Answer them out loud.\n"
                   "Rules: two or three short sentences, under 45 words. Answer what they actually asked, first. For anything about their computer use ONLY the facts below, and only if they ask. Never invent a number, a program or an event. "
                   "If you don't know, say so in character. You can't do anything to the computer, so never promise to. Plain spoken words only: no lists, no stage directions, no emoji.\nFACTS ABOUT THE LISTENER'S COMPUTER RIGHT NOW: " + fx)
            try:
                for _ in range(2):
                    real = clean(self.brain.ask(sys, turns[-6:] + [dict(role='user', content=q)]), fx + ' ' + q + ' ' + shows.WHO[host])
                    if real: by = 'ai'; break
            except Exception: traceback.print_exc()
        if real is None and re.search(r'\bwho are you\b|\byour name\b', q.lower()): real = shows.SELF[host]
        if by == 'ai': text = real
        else: text = ' '.join(([] if turns else [random.choice(shows.OPEN[host])]) + [real or shows.DUNNO[host], random.choice(shows.CLOSE[host])])
        self.turns[host] = (time.monotonic(), (turns + [dict(role='user', content=q), dict(role='assistant', content=text)])[-6:])
        return dict(host=host, kind='call', question=q, text=text, fact={'code': 'from the desk' if known else 'from live readings', 'ai': 'AI answer'}[by] if real else 'no answer')
    def tidy(self): self.ears.tidy(); self.brain.tidy()
