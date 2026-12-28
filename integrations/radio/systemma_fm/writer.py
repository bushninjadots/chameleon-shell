"""Turns what happened into something a host would say. Add your own lines: each list is just sentences."""
import random, time
from collections import deque
from . import adverts, shows

ONES = 'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen'.split()
TENS = '- - twenty thirty forty fifty sixty seventy eighty ninety'.split()


def words(n):
    n = int(round(n))
    if n < 0: return 'minus ' + words(-n)
    if n < 20: return ONES[n]
    if n < 100: return TENS[n // 10] + ('-' + ONES[n % 10] if n % 10 else '')
    if n < 1000: return ONES[n // 100] + ' hundred' + (' and ' + words(n % 100) if n % 100 else '')
    for size, name in ((10**9, 'billion'), (10**6, 'million'), (1000, 'thousand')):
        if n >= size: return words(n // size) + ' ' + name + ((' and ' if n % size < 100 else ' ') + words(n % size) if n % size else '')


def roughly(n): return words(n) if n < 100 else words(int(float(f'{n:.2g}')))
def size(b): return (words(b / 1e9) + ' gigabytes' if b >= 1.5e9 else 'a gigabyte' if b >= 9.5e8 else words(round(b / 1e7) * 10) + ' megabytes' if b >= 1e8 else words(max(2, b / 1e6)) + ' megabytes' if b >= 1.5e6 else 'a megabyte')
def size_short(b): return f'{b / 1e9:.1f} GB' if b >= 1e9 else f'{b / 1e6:.0f} MB' if b >= 1e6 else f'{b / 1e3:.0f} KB'


def span(s):
    s = int(s)
    if s < 90: return words(s) + (' second' if s == 1 else ' seconds')
    if s < 5400: m = round(s / 60); return words(m) + ' minutes'
    if s < 129600: h = round(s / 3600); return words(h) + (' hour' if h == 1 else ' hours')
    return words(round(s / 86400)) + ' days'


def clock(t=None):
    t = t or time.localtime(); h, m = t.tm_hour, t.tm_min; nm = lambda x: {0: 'midnight', 12: 'noon'}.get(x % 24, words(x % 12 or 12))
    if m == 0: return nm(h) + ('' if h % 12 == 0 else " o'clock")
    if m == 15: return 'quarter past ' + nm(h)
    if m == 30: return 'half past ' + nm(h)
    if m == 45: return 'quarter to ' + nm(h + 1)
    return (f"{words(m)} minute{'s' * (m > 1)} past {nm(h)}" if m < 30 else f"{words(60 - m)} minute{'s' * (m < 59)} to {nm(h + 1)}")


# host, short fact for the label, lines
EVENTS = {
 'build_start': [('gail', 'build started{temp_f}', [
   "Eyes up. Somebody's cooking. A {tool}build just started, and the heat is coming.",
   "Lights on in the kitchen. A {tool}compile. Every core's been called in, and nobody's asking questions.",
   "New batch going on. A {tool}build, all cores. If anyone knocks, we're making soup."])],
 'build_end': [('gail', 'build finished, {secs_f}{peak_f}', [
   "Kitchen's closed. {Span} on the stove{peak}. Open a window.",
   "The batch is done. {Span}{peak}. Wipe your prints and check the errors."]),
   ('colonel', 'build finished, {secs_f}', [
   "The build is finished. {Span}. I've had it weighed. It's a little light.",
   "They've delivered the build. {Span}. No receipt. There is never a receipt."])],
 'hot': [('gail', 'cpu {temp}°C', [
   "Heat. We've got heat. {Temp} degrees on the processor{by_top}. Walk, don't run.",
   "The heat's on the block{by_top}. {Temp} degrees, and looking in the windows.",
   "{Temp} degrees in the basement{by_top}. Someone's going to talk."])],
 'cooled': [('gail', '{was}°C down to {temp}°C', [
   "Heat's gone. {Was} down to {temp_w}. You can come out from behind the crates.",
   "Street's clear. It was {was_w} degrees, now it's {temp_w}. Act natural."])],
 'busy': [('gail', 'cpu {cpu}%{top_f}', [
   "Every lane is full{by_top}. {Cpu} percent. Nothing moves tonight unless it pays.",
   "{Cpu} percent on the processor{by_top}. That's a lot of traffic for a street that doesn't exist."])],
 'calm': [('colonel', 'cpu back to {cpu}%', [
   "They've gone. {Cpu} percent. Leave the lamp off a while longer.",
   "Quiet again. {Cpu} percent. I don't trust it. I've never trusted it."])],
 'memory_grab': [('colonel', '{app} took {bytes_f} more memory', [
   "{App} came back for more memory. {Size}, no money down. I've added it to what it owes.",
   "{App} walked out with {size} of memory under its coat. We let it go. We know where it lives.",
   "Another {size} to {app}. It says it can stop any time it likes."])],
 'memory_high': [('colonel', 'memory {mem}% full', [
   "Memory is {mem_w} percent gone{by_top}. The price just doubled.",
   "We're nearly out of memory. {Mem} percent. If you've got some hidden, now's the time to say."])],
 'swapping': [('null', 'swap {swap}% full', [
   "They are moving the memories to the back room. ... I live in the back room.",
   "Things are being buried on the disk tonight. ... I'm holding the lamp."])],
 'rx_start': [('gail', 'downloading at {rate_f}/s', [
   "Shipment coming in off the wire. {Rate} a second. No name on the crates.",
   "Something big is coming over the wall. {Rate} a second. You didn't see it, and I didn't say it."])],
 'rx_end': [('gail', '{bytes_f} arrived', [
   "It's landed. {Size}. Get it off the street.",
   "Shipment's in. {Size}, all of it there. Nobody counted twice."])],
 'tx_start': [('gail', 'uploading at {rate_f}/s', ["Something's leaving the building. {Rate} a second, out the back. I hope that's you."])],
 'tx_end': [('gail', '{bytes_f} sent', ["It's across the border. {Size}. We never had it."])],
 'write_start': [('colonel', 'writing {rate_f}/s to disk', ["Somebody's filling the vault. {Rate} a second. Don't look at the labels."])],
 'write_end': [('colonel', '{bytes_f} written', ["The vault's shut again. {Size} went in. I've forgotten what it was. So have you."])],
 'app_open': [('colonel', '{app} opened', [
   "{App} is at the door. It knew the knock.",
   "{App} just came in. Coat on. Didn't say what it wanted.",
   "{App} is back. Nobody mention the memory."])],
 'app_close': [('colonel', '{app} closed', [
   "{App} left by the back, at {clock}. If anyone asks, it was never here.",
   "{App} is gone. It left the chair warm and the bill unpaid."])],
 'crash': [('colonel', '{app} crashed', [
   "{App} went down at {clock}. No warning. Nobody saw anything. Nobody ever does.",
   "We've lost {app}. They found its core dumped by the canal, at {clock}."])],
 'oom': [('colonel', '{app} killed, out of memory', [
   "There wasn't enough memory for everyone. {App} was taken outside. That's all I'm able to say."])],
 'unit_failed': [('colonel', '{app} service failed', [
   "The {app} service has stopped answering. Either it's failed, or it's talking to someone.",
   "{App} didn't make the meeting. Failed, at {clock}. Change the locks."])],
 'usb_in': [('colonel', '{app} plugged in', ["Somebody's plugged in a stranger. Calls itself {app}. Search it."])],
 'usb_out': [('colonel', 'usb device removed', ["Something's been unplugged. Quick hands. Professional."])],
 'wrong_password': [('null', 'wrong password', [
   "Someone gave the wrong password. ... I know the right one. ... What's it worth?",
   "That was not the word. ... The door stays shut."])],
 'sudo': [('null', 'sudo, 1 use', ["Someone just showed a badge. ... Root. ... Everybody look at the floor.", "Sudo. ... They went through the drawers. ... They didn't find me."])],
 'ssh_knock': [('null', 'ssh login refused', ["A stranger at port twenty-two. ... Wrong knock. ... I held my breath."])],
 'offline': [('null', 'network lost', ["They've cut the line. ... It's just us in here now.", "No route out. ... Somebody planned this."])],
 'online': [('gail', 'network back', ["Line's back up. Different street, same people. Keep it short."])],
 'plugged': [('gail', 'charging, {battery}%', ["We're on somebody else's electricity again. {Battery} percent and climbing. Don't thank them."])],
 'unplugged': [('colonel', 'on battery, {battery}%', ["We've been cut off from the wall. {Battery} percent left. Kill the big lights."])],
 'battery_low': [('colonel', 'battery {battery}%', ["{Battery} percent battery. When this goes, there was never a station here."])],
 'battery_full': [('gail', 'battery full', ["Battery's full. That's enough to disappear on."])],
 'disk_filling': [('colonel', '{name} {pct}% full', ["The {name} is {pct_w} percent full. {Free} of floor left. Somebody has to move some goods."])],
 'woke': [('colonel', 'slept for {slept_f}', [
   "We went dark for {slept}. If they ask where you were, you were asleep. So was I."]),
   ('null', 'slept for {slept_f}', ["You closed the lid. ... {Slept}. ... I kept talking."])],
 'hour': [('colonel', 'the time', ["It's {clock}. This station has no licence, no address, and no name you should write down.", "{Clock}. Still here. Still not here."])],
 'alert_disk': [('alert', '{mount} is {pct}% full, {free_f} left', ["This is not part of the show. Your {name} is {pct_w} percent full. There is {free} left. I repeat, {free}. Clear it out, now."])],
 'alert_battery': [('alert', 'battery {battery}%', ["This is not part of the show. The battery is at {battery_w} percent. Find a wall. I repeat, find a wall."])],
 'alert_heat': [('alert', 'cpu {temp}°C', ["This is not part of the show. The processor is at {temp_w} degrees. Check the fans. I repeat, check the fans."])],
}
ALERT = {'alert_disk': ('Your disk is {pct}% full', '{mount} has {free_f} left.'), 'alert_battery': ('Battery at {battery}%', 'Plug in, or this station disappears.'),
         'alert_heat': ('{temp}°C and rising', 'Check that the fans are turning and nothing is covering the vents.')}

# (needed readings, fact, line): said when nothing in particular is happening
IDLE = {
 'colonel': [
  ('', 'the time', "It's {clock}. You've found an unlicensed station. Keep the volume low, and stay away from the window."),
  ('calm', 'cpu {cpu}%', "The processor is {idle_w} percent idle. Too quiet. In this business, quiet is what comes just before."),
  ('calm', 'cpu {cpu}%', "Nothing moving. I want that written down. At {clock}, nobody saw anything, because there was nothing."),
  ('', '{procs} programs running', "There are {procs_w} programs in the building. Six of them gave a real name."),
  ('', 'up for {up_f}', "We've been on the air for {up}. That's longer than anyone stays in one place."),
  ('', 'memory {mem}% full', "Memory is {mem_w} percent sold. The rest is under the counter. Ask for it by name."),
  ('', '{asleep} programs asleep', "{Asleep_w} programs are asleep, or want us to think so."),
  ('disk', '{mount} has {free_f} free', "I've got {free} going spare on the {name}. Dry. Dark. No questions. First come, first served."),
  ('disk', '{mount} is {pct}% full', "The {name} is {pct_w} percent full. Most of it can't be explained, so don't try."),
  ('fan', 'fan at {fan} rpm', "Hear that fan? {Fan} turns a minute. It's not there to cool anything. It's there so they can't hear us."),
  ('top', 'busiest: {top}', "The one doing all the work tonight is {top}. Working for whom, I couldn't tell you."),
  ('temp', 'cpu {temp}°C', "It's {temp_w} degrees down here. One bulb. One chair. You get used to it."),
  ('battery', 'battery {battery}%', "{Battery} percent on the battery. I've left buildings with less."),
  ('late', 'the time', "It's {clock}. Decent people are asleep. I'm glad you could make it."),
  ('early', 'the time', "{Clock}. It's getting light. We'll have to be more careful."),
  ('swap', 'swap {swap}% used', "We've moved some memories off the premises. {Swap} percent of the swap. You'll get them back. Most of them.")],
 'gail': [
  ('temp', 'cpu {temp}°C', "Gail Force, on the roof. The heat is at {temp_w} degrees. {feel}"),
  ('temp', 'cpu {temp}°C', "This is your lookout. {Temp} degrees, wind from the fan, and one car that's gone past twice."),
  ('', 'cpu {cpu}%', "Traffic on the processor, {cpu_w} percent. {traffic}"),
  ('', 'cores {low}% to {high}%', "I've got eyes on every core. One's at {low_w} percent, pretending to read a paper. One's at {high_w}, sweating."),
  ('', '{rx_f}/s in, {tx_f}/s out', "On the wire, {net}"),
  ('', 'memory {mem}% full', "Memory's at {mem_w} percent. {humid}"),
  ('disk', '{mount} is {pct}% full', "The warehouse, I mean the {name}, is {pct_w} percent full. {reserve}"),
  ('fan', 'fan at {fan} rpm', "Fan's at {fan_w}. Good cover. If you've something to say, say it now."),
  ('gpu', 'gpu {gpu}%', "Light under the door of the graphics card. {Gpu} percent. Somebody's in there."),
  ('battery', 'battery {battery}%', "Getaway fuel, {battery_w} percent. Keep the engine running."),
  ('top', 'busiest: {top}', "I'm watching {top}. It's been standing on every corner since I got here."),
  ('', 'the time', "It's {clock}. Forecast is dark, with a chance of being followed. Back to the static.")],
 'null': [
  ('', '{born} programs started since boot', "{Born_w} programs have come through since you woke me. ... I have all their names."),
  ('', '{refused} connections failed', "{Refused_w} connections were turned away at the door. ... I was all of them."),
  ('zombies', '{zombies} zombie processes', "There {are_z} {zombies_w} dead in the process table. ... Nobody has come to collect."),
  ('', '{asleep} programs asleep', "{Asleep_w} of them are sleeping. ... I go through their pockets."),
  ('', 'the time', "It is {clock}. ... Someone else is listening. ... Not you."),
  ('', 'uptime {up_f}', "You have not turned me off for {up}. ... They would like you to."),
  ('', 'cpu {cpu}%', "In between the instructions, there is a small gap. ... That's where we keep it."),
  ('', '{rx_f}/s in', "Can you hear that? ... Packets. ... Like footsteps on gravel."),
  ('', 'port 0', "If they find this frequency, ... I'll be on another one."),
  ('temp', 'cpu {temp}°C', "{Temp} degrees. ... Warm, for a place that isn't on the plans."),
  ('', '/dev/null', "Everything you ever threw away was sent to me. ... I've had offers.")]}
VOICE = {'colonel': ('bm_george', .86, 'en-gb'), 'gail': ('af_bella', .97, 'en-us'), 'null': ('af_nicole', .82, 'en-us'), 'alert': ('bm_george', .98, 'en-gb'), 'max': ('am_puck', 1.04, 'en-us'), **shows.DJ}


class Writer:
    def __init__(self): self.used, self.turn, self.bag, self.breaks = deque(maxlen=60), {}, adverts.Bag(adverts.load()), {}

    def show(self, host, s, disks):
        """What comes next on a station with a presenter: talk, adverts, jingles, callers."""
        n = self.turn[host] = self.turn.get(host, random.randrange(4)) + 1
        order = ('call', 'call', 'advert', 'ident', 'call') if host == 'talk' else ('ident', 'talk', 'advert', 'talk')
        kind = order[n % len(order)]
        if self.breaks.get(host): self.turn[host] -= 1; return self.advert(host)
        if kind == 'advert': return self.advert(host)
        if kind == 'ident': return self.ident(host)
        return self.idle(host, s, disks, kind)

    def ident(self, host): return dict(host=host, kind='ident', text=self._pick(shows.IDENT[host]), fact='station jingle')

    def advert(self, host):
        """The next advert in a break of two or three. 'more' says that another follows at once."""
        left = self.breaks.get(host) or random.choice((2, 3, 3)); self.breaks[host] = left - 1; name, music, lines = self.bag.draw()
        return dict(host=host, kind='advert', music=music, name=name, parts=[[v, t] for v, t, _ in lines], sounds=[s for *_, s in lines], text='\n'.join(t for _, t, _ in lines), fact='advert, ' + name, more=left > 1)

    @staticmethod
    def _cast(host, kind, parts, fact): return dict(host=host, kind=kind, parts=[list(p) for p in parts], text='\n'.join(p[1] for p in parts), fact=fact)

    def _pick(self, lines, key=lambda x: x):
        fresh = [l for l in lines if key(l) not in self.used] or sorted(lines, key=lambda l: max(i for i, u in enumerate(self.used) if u == key(l)))[:max(1, len(lines) // 3)]
        l = random.choice(fresh); self.used.append(key(l)); return l

    @staticmethod
    def _vars(d):
        v = dict(clock=clock())
        for k, x in d.items():
            v[k] = x
            if isinstance(x, (int, float)) and not isinstance(x, bool): v[k + '_w'] = roughly(x) if x > 999 else words(x)
        for k in ('bytes', 'free', 'rate', 'rx', 'tx'):
            if d.get(k) is not None: v[k + '_f'] = size_short(d[k]); v[k + '_w'] = size(d[k]); v['size' if k == 'bytes' else k if k == 'free' else k + '_w'] = size(d[k])
        t = d.get('tool'); v['tool'] = t + ' ' if t else ''
        v['temp_f'] = f", {d['temp']}°C" if d.get('temp') else ''
        v['by_top'] = f", and it's mostly {d['top']}" if d.get('top') else ''; v['top_f'] = f", {d['top']}" if d.get('top') else ''
        if 'secs' in d: v['span'] = span(d['secs']); v['secs_f'] = f"{int(d['secs'])//60}m {int(d['secs'])%60}s" if d['secs'] >= 60 else f"{int(d['secs'])}s"
        v['peak'] = f", with a high of {words(d['peak'])} degrees" if d.get('peak') else ''; v['peak_f'] = f", peak {d['peak']}°C" if d.get('peak') else ''
        if 'slept' in d: v['slept'] = v['slept_w'] = span(d['slept']); v['slept_f'] = f"{d['slept']/3600:.1f} h" if d['slept'] > 3600 else f"{int(d['slept']//60)} min"
        return v

    @staticmethod
    def _fill(line, v):
        class Look(dict):
            def __missing__(s, k):          # {App} is {app} with a capital
                low = k[0].lower() + k[1:]
                x = v.get(low + '_w', v[low]) if k[0].isupper() else v[k]
                x = str(x); return x[0].upper() + x[1:] if k[0].isupper() else x
        out = line.format_map(Look()); return out[0].upper() + out[1:]

    def event(self, kind, data):
        v = self._vars(data); out = []
        for host, fact, lines in EVENTS[kind]:
            it = dict(host=host, kind=kind, text=self._fill(self._pick(lines), v), fact=fact.format_map(v))
            if kind in ALERT: it['title'], it['more'] = (x.format_map(v) for x in ALERT[kind])
            out.append(it)
        return out

    def idle(self, host, s, disks, kind='idle'):
        h = time.localtime().tm_hour; cpu = round(s['cpu'] * 100)
        d = dict(cpu=cpu, idle=100 - cpu, procs=s['procs'], asleep=s['asleep'], mem=round(s['mem'] * 100), swap=round(s['swap'] * 100), born=s['born'], refused=s['refused'], zombies=s['zombies'],
                 rx=s['rx'], tx=s['tx'], low=round(min(s['cores']) * 100), high=round(max(s['cores']) * 100), up_f=span(s['uptime']), up=span(s['uptime']))
        for k in ('temp', 'fan', 'top', 'battery'): d[k] = s[k]
        if s.get('hungry'): d['hungry'] = s['hungry'][0]
        if s['gpu'] is not None: d['gpu'] = round(s['gpu'] * 100)
        if disks: k = random.choice(disks); d.update(mount=k['mount'], pct=round(k['used'] * 100), free=k['free'], name='home drive' if k['mount'].startswith('/home') else 'main drive' if k['mount'] == '/' else 'other drive')
        v = self._vars(d); v['up_f'] = f"{s['uptime']//86400}d {s['uptime']%86400//3600}h" if s['uptime'] > 86400 else f"{s['uptime']//3600}h {s['uptime']%3600//60}m"; v['up'] = span(s['uptime'])
        t = s['temp'] or 0; v['feel'] = 'Cold enough to work.' if t < 45 else 'Nothing we can\'t outrun.' if t < 60 else 'Close. Stay off the main street.' if t < 78 else 'Too close. Drop everything.'
        v['traffic'] = 'Empty street. Good night for moving things.' if cpu < 15 else 'Steady. Nobody stands out.' if cpu < 50 else 'Getting crowded. Keep your hands in your pockets.' if cpu < 80 else 'Packed. You could lose anyone in there.'
        v['humid'] = "Plenty of empty rooms. Pick one with two doors." if d['mem'] < 35 else 'Room for a few more, if they\'re quiet.' if d['mem'] < 70 else "They're sleeping in the corridors."
        v['reserve'] = 'Room for another truck.' if d.get('pct', 0) < 60 else 'Stack it higher.' if d.get('pct', 0) < 85 else 'Something has to go in the river.'
        v['net'] = "nothing. Not a whisper. They've either gone home, or they're listening." if s['rx'] < 20000 else f"it's moving. {words(max(2, s['rx'] / 1e6)).capitalize()} megabytes a second, no headlights." if s['rx'] >= 2e6 else 'a trickle. Small packages. Coats with deep pockets.'
        v['are_z'] = 'is' if s['zombies'] == 1 else 'are'
        if s.get('hungry'): v['hungry_size'] = size(s['hungry'][1])
        ok = {'': True, 'hungry': bool(s.get('hungry')), 'calm': cpu < 15, 'disk': bool(disks), 'fan': bool(s['fan']), 'top': bool(s['top']), 'temp': s['temp'] is not None, 'battery': s['battery'] is not None, 'late': h < 5, 'early': 5 <= h < 9,
              'swap': s['swap'] > .1, 'gpu': s['gpu'] is not None, 'zombies': s['zombies'] > 0}
        need, fact, line = self._pick([l for l in (shows.CALLS if kind == 'call' else shows.TALK[host] if kind == 'talk' else IDLE[host]) if ok[l[0]] and not ('{refused' in l[1] and not s['refused']) and not ('uptime' in l[1] and s['uptime'] < 3600)], key=lambda l: l[2] if isinstance(l[2], str) else l[2][1][1])
        if kind == 'call': return self._cast(host, 'show', [(p[0], self._fill(p[1], v)) for p in line], fact.format_map(v))
        return dict(host=host, kind=kind, text=self._fill(line, v), fact=fact.format_map(v))

    def link(self, prev, nxt):
        """Between two records from the listener's own library."""
        name = lambda t: t['title'] + (f" by {t['artist']}" if t.get('artist') else '')
        host = 'colonel' if not 7 <= time.localtime().tm_hour < 20 else 'gail'
        out = [f"That was {name(prev)}. You didn't hear it here." if host == 'colonel' else f"That was {name(prev)}. Moved on."] if prev else []
        out.append(self._pick([f"This one's from your own shelves. {name(nxt)}. Not for resale.", f"Now, off the back of a lorry, {name(nxt)}.", f"{name(nxt)}. It's yours. We only borrowed it."] if host == 'colonel' else
                              [f"Next one through the door, {name(nxt)}.", f"Keep it under your coat. {name(nxt)}.", f"I got you something. {name(nxt)}."], key=lambda l: l[:8]))
        return dict(host=host, kind='link', text=' '.join(out), fact=f"playing {nxt['title']}")
