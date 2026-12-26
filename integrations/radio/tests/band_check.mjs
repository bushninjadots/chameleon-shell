// Plays every programme for ten minutes on a pretend sound desk and counts the parts still plugged in. Run by test_radio.py.
import { readFileSync } from 'node:fs';
const Band = new Function(readFileSync(new URL('../systemma_fm/web/music.js', import.meta.url), 'utf8') + ';return Band')();
let now = 0, bent = 0; const live = new Set(), running = [];
const param = () => new Proxy({ value: 0 }, { get: (o, k) => k in o ? o[k] : k === 'isParam' ? true : () => {}, set: (o, k, v) => (o[k] = v, true) });
const node = () => { let bends = 0; const heard = [], own = { connect(to) { if (to.isParam) { bent++; bends++ } return to }, disconnect(p) { if (p) { bent--; bends-- } else { live.delete(me); bent -= bends; bends = 0 } }, addEventListener: (k, f) => heard.push(f),
  start(t) { own.at = t; running.push(own) }, stop(t) { own.end = t }, finish() { heard.forEach(f => f()) } }, me = new Proxy(own, { get: (o, k) => k in o ? o[k] : typeof k === 'string' && k !== 'isParam' ? o[k] = param() : undefined }); live.add(me); return me };
const desk = new Proxy({ sampleRate: 800, get currentTime() { return now }, createBuffer: (ch, n, sr) => ({ duration: n / sr, getChannelData: () => new Float32Array(n) }) }, { get: (o, k) => k in o ? o[k] : node });
const band = Band(desk), all = Object.fromEntries(Object.keys(band.out).map(k => [k, true])), base = live.size, wires = bent, most = [];
band.feel({ cpu: .9, rx: 1e7, tx: 1e6, read: 1e7, write: 1e7, temp: 80, cores: [.9, .4, .7, .2] });
for (; now < 600; now += .25) { band.tick(all, .5);
  for (let i = running.length; i--;) { const s = running[i], end = s.end ?? (s.buffer ? s.at + s.buffer.duration / (s.playbackRate?.value || 1) : Infinity); if (end <= now) { running.splice(i, 1); s.finish() } }
  if (now % 60 === 0) most.push(live.size - base) }
band.tick({}, .5); for (const s of running.splice(0)) if (s.end !== undefined || s.buffer) s.finish();
console.log(JSON.stringify({ most, left: live.size - base, bent: bent - wires }));
