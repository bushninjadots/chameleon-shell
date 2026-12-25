"""Speaks everything that never changes, so that listeners' computers do not have to. Needs ffmpeg and the installed voices.
python make_spoken.py MODELS [part/parts]     Run it again after editing adverts.txt, the jingles or the callers."""
import json, os, subprocess, sys
from systemma_fm import adverts, shows, voice
from systemma_fm.writer import Writer

part, parts = map(int, (sys.argv[2] if len(sys.argv) > 2 else '0/1').split('/')); V = voice.Voice(sys.argv[1]); os.makedirs(voice.READY, exist_ok=True)
items = [dict(host='hop', kind='advert', music=m, name=n, parts=[[v, t] for v, t, _ in l], sounds=[s for *_, s in l], text='\n'.join(t for _, t, _ in l)) for n, m, l in adverts.load('/nonexistent')]
items += [dict(host=h, kind='ident', text=t) for h in shows.IDENT for t in shows.IDENT[h]]
items += [Writer._cast('talk', 'show', l, '') for need, fact, l in shows.CALLS if not any('{' in t for _, t in l)]
want = {V.tag(i) for i in items}
if part == 0:
    for f in os.listdir(voice.READY):
        if f.split('.')[0] not in want: os.remove(os.path.join(voice.READY, f))
for n, it in enumerate(items):
    f = os.path.join(voice.READY, V.tag(it))
    if n % parts != part or os.path.exists(f + '.json'): continue
    it['id'] = n; w = V.wav(it); subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '-', '-b:a', '64k', f + '.mp3'], input=w, check=True)
    with open(f + '.json', 'w') as h: json.dump(it['cues'], h)
    print(n, it['text'][:50].replace('\n', ' '), flush=True)
