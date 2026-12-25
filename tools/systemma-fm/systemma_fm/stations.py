"""What a remote control needs to draw the radio: the stations and what callers ask."""
import functools, os, re

WEB = os.path.join(os.path.dirname(__file__), 'web')


@functools.lru_cache
def read():
    with open(os.path.join(WEB, 'stations.js')) as f: s = f.read()
    kind = dict(re.findall(r"(\w+):'([^']*)'", re.search(r'const KIND=\{(.*?)\};', s)[1]))
    st = [dict(id=i, f=float(f), name=n, short=b, kind=kind[i]) for i, f, n, b in re.findall(r"\{id:'(\w+)',f:([\d.]+),name:'([^']*)',short:'([^']*)'", s)]
    return {'stations': sorted(st, key=lambda x: x['f']), 'low': 86, 'high': 109, 'asks': re.findall(r"'([^']*)'", re.search(r'const ASKS=\[(.*?)\];', s)[1])}
