"""The news on 96.4: Max Buffer reads what the shell found at the sources you follow (tools/news.py writes it down, Settings > Panels > News).

The jokes are written here by hand and the stories are the sources' own words. With the AI model a long story is told again in fewer words, and that
version is thrown away when it has a number, a name or a quote that the source does not have.
"""
import json, os, random, re, threading, time, traceback

STORE = os.path.join(os.environ.get('XDG_STATE_HOME') or os.path.expanduser('~/.local/state'), 'chameleon', 'news.json')
FRESH = 7 * 86400
WHO = 'max'
GAIL = 'af_bella'

HELLO = ["This is Breaking Change, ninety-six point four. I'm Max Buffer, and I have read everything so that you can pretend you did.", "Max Buffer here, on Breaking Change. The headlines are fresh. The coffee is from the last administration.",
         "You're listening to Breaking Change. I'm Max Buffer, and I haven't stopped talking since boot."]
AHEAD = ["Coming up, {a}. And later, {b}.", "On the desk tonight. {a}. Also, {b}.", "Stay with me for this one. {a}. And if you behave, {b}."]
LEAD = {'news': ["This one comes from {s}.", "Over to {s}.", "{s} has the story.", "On the wire from {s}."], 'topic': ["You asked me to keep an ear out for {s}. Here it is.", "More about {s}."],
        'game': ["Gamers, put the controller down. {s} has changed.", "Something new in {s}.", "Patch notes. I read them so you don't have to. {s}."], 'project': ["{s} has something new out.", "From the workshop of {s}."],
        'youtube': ["New video from {s}.", "{s} pressed upload."], 'podcast': ["New episode of {s}.", "{s} is back behind the microphone. My people."], 'social': ["{s} has posted. Let's all stay calm.", "A word from {s}."]}
REACT = ["Okay. Wow.", "I'll allow it.", "Write that down.", "And they just say that out loud.", "I need a second.", "Somebody had a busy week.", "I read that twice. It's still true.", "Huh. Good for them.", "That is a sentence I did not expect to say on air.", "My producer is nodding. I don't have a producer."]
CHAT = [[(GAIL, "Max, can you turn it down? I'm trying to be a lookout."), (WHO, "Gail Force, everybody. She does the weather and the complaining.")], [(GAIL, "Is that true, Max?"), (WHO, "It's on the desk, Gail. If it's on the desk, it's true. That's what the desk is for.")],
        [(GAIL, "I could have told you that from up here."), (WHO, "And yet you didn't.")], [(WHO, "Gail, thoughts?"), (GAIL, "I'm on a roof, Max. My thoughts are about the roof.")]]
AGAIN = ["That's the whole pile. If you've just tuned in, let's go round again.", "And that was everything. So, naturally, here it is again.", "No more news. I checked under the desk. From the top, then."]
EMPTY = ["I have a desk, a microphone and no news at all. Follow something in Settings, Panels, News, and I'll read it to you.", "Max Buffer, live, with nothing to say. It's never stopped me before. Pick a site, a channel or a game in Settings, Panels, News.",
         "Tonight's top story: there is no top story. Give me a source in Settings, Panels, News, and I'll be unbearable about it."]
IDLE = ["Quiet on the wire. Too quiet. No, wait, that's just how quiet sounds.", "We now go live to nobody, who has nothing to add. Thank you, nobody.", "A reminder that this station is not licensed, insured or, legally speaking, a station."]
CUT = ["We interrupt this programme for breaking news.", "Breaking news. Max Buffer here, and I have the microphone now.", "Stop the record. This just in.", "This is Max Buffer, on every frequency at once. Breaking news."]
BACK = ["Back to {w}, who is already complaining.", "That's the news. {W}, you can have your station back.", "And now back to {w}, already in progress."]
BACK_ANY = ["Back to your programme, already in progress.", "That's the news. As you were."]
GRAVE = re.compile(r"\b(dead|dies|died|dying|deaths?|kill\w*|murder\w*|war|wars|attack\w*|shoot\w*|shot|crash\w*|victims?|injur\w*|wounded|suicide|cancer|disaster|earthquake|flood\w*|wildfires?|bomb\w*|hostages?|abus\w*|rape\w*|assault\w*|funeral|tragedy|terror\w*|genocide|obituary|missing|famine|massacre|laid off|layoffs?)\b", re.I)

SAY = """You rewrite one news item so a radio host can say it. Reply with the story only: two to four short spoken sentences, under 65 words.
Use only what the item says. No opinion, no joke, no quote, no comparison. Speak about the source as "they", never "we"."""
SMALL = set("the a an they it its if in on and but so this that there you your new old for now when users some many most anyone people after before while without with also he she their his her these those one two three as at by to from all both each then not no what who how is are was were".split())


def faithful(told, item):
    """Is every number, name and quote in the source as well?"""
    low = item.lower(); have = set(re.findall(r"[a-z0-9]+", low))
    if re.search(r'["“”«»]', told) or any(n.strip('.,') not in re.findall(r'\d+(?:[.,]\d+)*', item) for n in re.findall(r'\d[\d.,]*', told)): return False
    if not 8 <= len(told.split()) <= 95 or re.search(r"\b(as an ai|language model|the item|here is)\b", told, re.I): return False
    for s in re.split(r'(?<=[.!?])\s+', told):
        for n, w in enumerate(re.findall(r"[A-Za-z][\w'’-]*", s)):
            w = re.sub(r"['’]\w*$", '', w).lower() if w[0].isupper() else ''
            if w and w not in SMALL and not all(p in have for p in re.findall(r'[a-z0-9]+', w)) and (n or w not in low and len(w) > 3 and not w.endswith(('ing', 'ed', 'ly', 's'))): return False
    return True


def spoken(t):
    t = re.sub(r'https?://\S+|www\.\S+', '', str(t or '')); t = re.sub(r'[*_#`|<>\[\]{}~^\\"“”«»]|(?<!\w)@(?=\w)', '', t).replace('&', ' and ').replace('…', '.').replace(' - ', ', ').replace('–', ', ').replace('—', ', ')
    t = ''.join(c for c in t if c.isalnum() or c in " .,;:!?'’%-+/$€£()"); t = re.sub(r'\bHyprland\b', 'Hyperland', re.sub(r'\s+([.,;:!?])', r'\1', re.sub(r'\s+', ' ', t)))
    return re.sub(r'([.,;:!?])(?:\s*[.,;:])+', r'\1', t).strip(' ,;') if re.search(r'\w', t) else ''


def ended(t): return t if not t or t[-1] in '.!?' else t.rstrip(',;:') + '.'
def sentences(t): return [s for s in re.split(r'(?<=[.!?])\s+(?=[A-Z0-9(])', t) if s.strip()]


class Desk:
    def __init__(self, brain=None, store=STORE):
        self.brain, self.store, self.seen, self.all, self.told, self.short = brain, store, None, [], [], {}
        self.turn, self.last, self.used, self.lock, self.busy = 0, None, [], threading.RLock(), False

    def items(self):
        try:
            at = os.stat(self.store).st_mtime_ns
            if at != self.seen:
                with open(self.store) as f: got = json.load(f)['show']['items']
                self.all = [i for i in got if isinstance(i, dict) and isinstance(i.get('id'), str) and isinstance(i.get('title'), str) and spoken(i['title'])]; self.seen = at
        except (OSError, ValueError, KeyError, TypeError, AttributeError): self.all, self.seen = [], None
        now = time.time(); when = lambda i: i['at'] if isinstance(i.get('at'), (int, float)) else 0
        return [i for i in self.all if not when(i) or now - when(i) < FRESH] or self.all[:6]      # a slow week is better than silence

    def _pick(self, lines):
        fresh = [l for l in lines if str(l) not in self.used] or lines; l = random.choice(fresh); self.used = (self.used + [str(l)])[-40:]; return l

    def _next(self):
        """The newest that was not told, and not twice in a row from one source when there is another."""
        left = [i for i in self.items() if i['id'] not in self.told]
        return next((i for i in left if not self.last or i.get('from') != self.last.get('from')), left[0] if left else None)

    @staticmethod
    def _item(kind, parts, fact, **k): return dict(host=WHO, kind=kind, parts=[[w if w != WHO else None, t] for w, t in parts], text=' '.join(t for _, t in parts), fact=fact, **k)

    def next(self, advert, ident):
        """What Max says next. advert() and ident() make those of the station."""
        with self.lock:
            here = self.items(); n = self.turn; self.turn += 1
            if not here:
                if n % 4 == 2: return advert()
                return self._item('talk', [(WHO, self._pick(EMPTY if n % 2 == 0 else IDLE))], 'no sources yet')
            if n == 0: return self._hello(here)
            if n % 5 == 3: return advert()
            if n % 10 == 7: return ident()
            i = self._next(); first = []
            if not i: self.told, first = [], [(WHO, self._pick(AGAIN))]; i = self._next()
            self.told = (self.told + [i['id']])[-300:]; self.last = i; it = self._item('story', first + self.story(i, n), f"{spoken(i.get('source')) or 'the wire'}", url=i.get('url') or '')
        self.prepare(); return it

    def _hello(self, here):
        p = [(WHO, self._pick(HELLO))]; two = {i.get('from'): i for i in here[::-1]}; a = [ended(spoken(i['title'])).rstrip('.') for i in sorted(two.values(), key=here.index)[:2]]      # the newest of two sources
        if len(a) == 2: p.append((WHO, self._pick(AHEAD).format(a=a[0], b=a[1])))
        elif a: p.append((WHO, f"Coming up, {a[0]}."))
        self.prepare(); return self._item('talk', p, f"{len(here)} stories on the desk")

    def story(self, i, n=0):
        s = spoken(i.get('source')) or 'the wire'; p = [(WHO, self._pick(LEAD.get(i.get('kind')) or LEAD['news']).format(s=s)), (WHO, ended(spoken(i['title'])))]
        p += [(WHO, x) for x in self.body(i)]
        if GRAVE.search(i['title'] + ' ' + str(i.get('text') or '')): return p
        if n % 4 == 1: return p + self._pick(CHAT)
        return p + ([(WHO, self._pick(REACT))] if n % 2 else [])

    def body(self, i, most=85):
        """The story itself: a list of changes, the shorter version if there is one, or the source's first sentences."""
        l = [spoken(x) for x in i.get('list') or [] if isinstance(x, str) and spoken(x)]
        if len(l) > 2:
            out = [f"What changed. {ended(l[0])}"] + [ended(x) for x in l[1:6]]; left = len(l) - 6
            return out + ([f"And {left} more, if you like reading."] if left > 1 else [])
        if i['id'] in self.short: return sentences(self.short[i['id']])
        out, n = [], 0
        for x in sentences(spoken(i.get('more') or i.get('text'))):
            n += len(x.split())
            if out and n > most: break
            out.append(ended(x))
        return out

    def flash(self, items, station=None, names={}):
        """What just came in, short, for every station at once. None when there is nothing to say."""
        p = []
        for i in [i for i in items if isinstance(i, dict)][:3] if isinstance(items, list) else []:
            i = {**i, 'id': str(i.get('id') or '')}; title = ended(spoken(i.get('title')))
            if not title: continue
            if p: p.append((WHO, random.choice(["Also.", "There's more.", "And another one."])))
            if i.get('say'): p += [(WHO, ended(spoken(x))) for x in sentences(spoken(i['say']))]
            else: p += [(WHO, self._pick(LEAD.get(i.get('kind')) or LEAD['news']).format(s=spoken(i.get('source')) or 'the wire')), (WHO, title)] + [(WHO, x) for x in self.body(i, 40)]
            with self.lock: self.told = (self.told + [i['id']])[-300:]
        if not p: return None
        w = names.get(station) if station != WHO else None; back = self._pick(BACK).format(w=w, W=w[0].upper() + w[1:]) if w else self._pick(BACK_ANY)
        return self._item('breaking', [(WHO, self._pick(CUT))] + p + [(WHO, back)], 'breaking news')

    def prepare(self):
        """The next story in fewer words, while this one is being read."""
        i = self._next(); long = spoken((i or {}).get('more'))
        if not i or self.busy or i['id'] in self.short or len(long.split()) < 60 or len(i.get('list') or []) > 2 or not (self.brain and self.brain.available()): return
        self.busy = True; threading.Thread(target=self._shorten, args=(i, long), daemon=True).start()

    def _shorten(self, i, long):
        try:
            item = f"{spoken(i['title'])}. {long}"
            for _ in range(2):
                t = re.sub(r'(?s)<think>.*?(</think>|$)', '', self.brain.ask(SAY, [dict(role='user', content=f"Source: {spoken(i.get('source'))}. ITEM: {item[:2000]} /no_think")], 150)).strip()
                if faithful(t, f"{item} {i.get('source')}"):
                    self.short[i['id']] = ended(spoken(sentences(t) and t))
                    while len(self.short) > 60: self.short.pop(next(iter(self.short)))
                    return
        except Exception: traceback.print_exc()      # then it is read as it was written
        finally: self.busy = False

    def answer(self, q):
        """A listener on the phone about the news, or None."""
        q = q.lower(); here = self.items(); has = lambda rx: re.search(rx, q)
        with self.lock:
            if self.last and has(r"\b(tell me more|more about|what was that|say (that|it) again|repeat|again)\b"):
                i = self.last; more = [ended(x) for x in sentences(spoken(i.get('more') or i.get('text')))][:6] or ["That's all they wrote."]
                return ' '.join([f"That was {ended(spoken(i['title']))}"] + more)
            if has(r"\b(news|headlines?|stories|what's new|whats new|happening in the world|skip|next)\b"):
                if not here: return "There's nothing on the desk. Follow something in Settings, Panels, News."
                return ' '.join([f"{len(here)} stories on the desk." if len(here) > 1 else "One story on the desk."] + [f"{spoken(i.get('source')) or 'The wire'} has {ended(spoken(i['title']))}" for i in sorted({i.get('from'): i for i in here[::-1]}.values(), key=here.index)[:3]])
        return None
