// The radio without a window. The transmitter (remote.py) starts this when someone turns the radio on from outside the
// browser, and stops it when they turn it off. Orders come in as JSON lines, what is on air goes out as JSON lines.
import { AudioContext } from 'node-web-audio-api';
import { execFile, spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createInterface } from 'node:readline';

const WEB = new URL('../web/', import.meta.url), src = f => readFileSync(new URL(f, WEB), 'utf8');
const { ST, NUL, TUNES, GAP, LINES, WHOM, CELLAR } = new Function(src('stations.js') + ';return{ST,NUL,TUNES,GAP,LINES,WHOM,CELLAR}')();
const Band = new Function(src('music.js') + ';return Band')();
const BASE = process.argv[2], LO = 86, HI = 109;
const say = o => process.stdout.write(JSON.stringify(o) + '\n'), sleep = ms => new Promise(r => setTimeout(r, ms));
process.stdout.on('error', () => process.exit()); process.on('unhandledRejection', e => console.error('radio:', e));

// ---- orders, and what the person last left it at
let f = 88.1, target = null, vol = .8, records = false, met = {}, watched = false;
let live = {}, S = { cpu: .1, cores: [.1, .1, .1, .1], temp: null, mem: .4, rx: 0, tx: 0, read: 0, write: 0 }, alarm = null, alarmSrc = null;
const phone = { host: null, note: '', turn: 0 }, clamp = (x, a, b) => Math.max(a, Math.min(b, Number(x) || 0));
const near = () => ST.reduce((a, b) => Math.abs(f - a.f) < Math.abs(f - b.f) ? a : b), pull = s => { const d = Math.abs(f - s.f); return d < .18 ? 1 : Math.max(0, 1 - (d - .18) / .95) };
const who = () => { const s = near(); return pull(s) > .3 ? s : NUL };

// ---- the desk: every host has a cheap microphone, every station a fader
const AC = new AudioContext({ latencyHint: 'playback', sampleRate: 48000, ...(process.env.SYSTEMMA_SILENT ? { sinkId: { type: 'none' } } : {}) });
const stuck = setTimeout(() => { console.error('radio: the sound system did not answer'); process.exit(1) }, 12000); await AC.resume(); clearTimeout(stuck);
const gn = (v, to) => { const g = AC.createGain(); g.gain.value = v; if (to) g.connect(to); return g };
const out = gn(vol, AC.destination), lim = AC.createDynamicsCompressor(); lim.threshold.value = -9; lim.ratio.value = 8; lim.attack.value = .004; lim.release.value = .16; lim.connect(out);
const master = gn(1, lim), B = Band(AC), fader = {}, bed = {}, an = {}, mic = {}, wired = {}, was = new Map();
const hiss = AC.createBuffer(1, AC.sampleRate * 3, AC.sampleRate); { const d = new Float32Array(hiss.length); let k = 0; for (let i = 0; i < d.length; i++) { k = k * .72 + (Math.random() * 2 - 1) * .28; d[i] = k * 1.5 + (Math.random() < .0004 ? (Math.random() - .5) * 2.4 : 0) } hiss.copyToChannel(d, 0) }
const noise = gn(0, master), nz = AC.createBufferSource(); nz.buffer = hiss; nz.loop = true; nz.connect(noise); nz.start();
const sq = AC.createOscillator(), sqg = gn(0, master); sq.connect(sqg); sq.start();
function chain(h, to) {
  const [lo, hi, dr, v] = LINES[h], a = AC.createBiquadFilter(), b = AC.createBiquadFilter(), c = AC.createDynamicsCompressor(), w = AC.createWaveShaper(), k = new Float32Array(513);
  a.type = 'highpass'; a.frequency.value = lo; b.type = 'lowpass'; b.frequency.value = hi; c.threshold.value = -24; c.ratio.value = 4; for (let i = 0; i < 513; i++) k[i] = Math.tanh((i / 256 - 1) * dr) / Math.tanh(dr); w.curve = k;
  a.connect(b); b.connect(c); c.connect(w); w.connect(gn(v, to));
  if (h === 'null') { const e = AC.createDelay(1); e.delayTime.value = .23; const fb = gn(.5, e); w.connect(e); e.connect(fb); e.connect(gn(.22, to)) } return a }
for (const i of [...Object.keys(B.out), 'alert', 'caller', 'flash']) {
  fader[i] = gn(i === 'alert' || i === 'caller' || i === 'flash' ? 1 : 0); wired[i] = 0; an[i] = AC.createAnalyser(); an[i].fftSize = 512; an[i].smoothingTimeConstant = .55; mic[i] = chain(i, an[i]);
  if (B.out[i]) { bed[i] = gn(1, fader[i]); B.out[i].connect(bed[i]); if (i === 'engine') B.out[i].connect(an[i]) } an[i].connect(i === 'engine' ? gn(0, fader[i]) : fader[i]) }
mic.dj = chain('colonel', fader.engine); const deckIn = gn(.5, fader.engine);
const ramp = (p, v, t, c) => p.setTargetAtTime(v, t, c);
// a station nobody can hear is unplugged, so that its echoes cost nothing. It stays in for a few seconds to let them ring out
const plug = (i, v, now) => { if (v) { if (!wired[i]) fader[i].connect(master); wired[i] = now + 6 } else if (wired[i] && now > wired[i]) { fader[i].disconnect(); wired[i] = 0 } };

// ---- the transmitter
const get = async p => { const r = await fetch(BASE + p); if (!r.ok) throw Error(p + ' ' + r.status); return r };
const post = async (p, body) => { const r = await fetch(BASE + p, { method: 'POST', body, headers: { Origin: BASE } }); if (!r.ok) throw Error(p + ' ' + r.status); return r.json() };
async function sound(it) { try { const r = await get(`/api/voice/${it.id}.wav`), c = r.headers.get('X-Cues'); if (c) it.cues = c.split(',').map(Number); return await AC.decodeAudioData(await r.arrayBuffer()) } catch (e) { console.error('radio:', e.message); return null } }
async function feed() {
  for (;;) {
    try { live = await (await get('/api/hello')).json(); S = live.state; const r = await get('/api/live'), dec = new TextDecoder(); let b = '';
      for await (const c of r.body) { b += dec.decode(c, { stream: true }); let i; while ((i = b.indexOf('\n\n')) >= 0) { const [e, d] = b.slice(0, i).split('\n'); b = b.slice(i + 2); heard(e.slice(7), JSON.parse(d.slice(6))) } }
    } catch (e) { console.error('radio:', e.message) } await sleep(1500) } }
function heard(kind, d) { if (kind === 'state') S = d; else if (kind === 'alert') siren(d); else if (kind === 'flash') { flashes.push(d); flashes.splice(0, flashes.length - 3) } else { const q = H[d.host]; if (q && d.kind !== 'hour' && q.ready && q.ready.it.kind === 'idle') q.ready = null } }

// ---- each host prepares one line ahead, then speaks, then lets the music breathe
const H = {}; for (const h in GAP) H[h] = { cur: null, ready: null, busy: false, rest: h === 'engine' ? 70 : 0, last: null, src: null };
async function prepare(h) { const q = H[h]; q.busy = true; const turn = q.turn = (q.turn || 0) + 1; try { const it = await (await get('/api/next/' + h)).json(), b = await sound(it); if (q.turn === turn) q.ready = { it, b } } catch { q.rest = AC.currentTime + 3 } finally { if (q.turn === turn) q.busy = false } }
function speak(h) {
  const q = H[h], { it, b } = q.ready; q.ready = null; const t = AC.currentTime + .12, len = b ? b.duration : it.text.split(' ').length * .36 + 1; q.cur = { it, t, end: t + len }; q.last = it;
  if (b) { q.src = play(b, mic[h], t); key(h, t - .09); key(h, t + len + .02) }
  ramp(bed[h].gain, it.kind === 'advert' ? 0 : .42, t, .15); if (!it.more) ramp(bed[h].gain, 1, t + len, .7); const [a, z] = GAP[h]; q.rest = t + len + (it.more ? .3 : a + Math.random() * (z - a)) }
function play(b, to, t) { const s = AC.createBufferSource(); s.buffer = b; s.connect(to); s.start(t); return s }
function key(h, t) { const s = AC.createBufferSource(), g = gn(0, mic[h]); t = Math.max(AC.currentTime, t); s.buffer = hiss; s.connect(g); g.gain.setValueAtTime(.3, t); g.gain.exponentialRampToValueAtTime(.004, t + .075); s.start(t, Math.random() * 2, .09) }
function hush(h) { const q = H[h]; quiet(q.src); if (q.cur) ramp(bed[h].gain, 1, AC.currentTime, .4); q.cur = q.ready = q.src = null; q.turn = (q.turn || 0) + 1; q.busy = false; q.rest = 0 }
const quiet = s => { try { s && s.stop() } catch {} };
function run() {
  if (target !== null) { f += (target - f) * .22; if (Math.abs(target - f) < .004) { f = target; target = null } }
  const now = AC.currentTime, s = near(), off = 1 - pull(s), o = {}; for (const q of ST) o[q.id] = pull(q) ** 1.6; o.null = clamp((off - .45) / .4, 0, 1) * .95;
  const a = (p, v) => { v = alarm ? 0 : v; const w = was.get(p); if (w === undefined || Math.abs(w - v) > .002 || w !== v && v === 0) { was.set(p, v); ramp(p, v, now, .05) } };
  for (const i in o) { a(fader[i].gain, o[i]); plug(i, o[i] > .003 && !alarm, now) } plug('alert', !!alarm, now); plug('caller', !!phone.host, now);
  a(noise.gain, off < .02 ? 0 : .05 + .24 * Math.sin(Math.min(1, off * 1.15) * Math.PI * .5) * (1 - o.null * .62)); a(sqg.gain, off > .05 && off < .75 ? .022 : 0); a(sq.frequency, 300 + Math.abs(f - s.f) * 2100);
  B.feel(S); const on = {}; for (const i in o) on[i] = o[i] > .01 && !alarm; if (records && tape) on.engine = false; B.tick(on, .5);
  cutIn(now);
  for (const h in H) { const q = H[h]; if (q.cur && now > q.cur.end) q.cur = null; if (o[h] < .05 || alarm || flash || phone.host === h || h === 'engine' && records) continue;
    if (!q.cur && q.ready && now >= q.rest) speak(h); if (!q.ready && !q.busy && (now > q.rest - 14 || q.cur && q.cur.it.more)) prepare(h) }
  if (records && o.engine > .05 && !alarm) deck(); else if (tape && !(records && o.engine > .003)) eject();
  if (phone.host && target === null && who().id !== phone.host) hang();      // tuned away: nobody is on the line any more
  if (!met[s.id] && off < .05) met[s.id] = 1; show() }

// ---- the listener's own records, on 101.3. ffmpeg reads the song a few seconds ahead, so a long one costs no memory
let tape = null, tapeId = 'first', tapeBusy = false, tapeTurn = 0;
const eject = () => { tapeTurn++; if (tape) { tape.kill(); tape = null } ramp(bed.engine.gain, 1, AC.currentTime, .3) };
async function deck() {
  if (tape || tapeBusy) return; tapeBusy = true; const turn = tapeTurn, gone = () => turn !== tapeTurn, sources = new Set(); let ff = null, stop = false;
  const me = tape = { track: null, link: null, kill() { stop = true; ff && ff.kill('SIGKILL'); sources.forEach(quiet) } };
  try { const r = await (await get('/api/record/' + tapeId)).json(); if (gone()) return; me.link = r.link; tapeId = r.track.id; const b = await sound(r.link); if (gone()) return;
    let t = AC.currentTime + .3; if (b) { ramp(bed.engine.gain, .35, t, .2); sources.add(play(b, mic.dj, t)); t += b.duration + .2 }
    await sleep(Math.max(0, (t - AC.currentTime) * 1000 - 400)); if (gone()) return; me.track = r.track; tapeBusy = false;
    ff = spawn('ffmpeg', ['-v', 'error', '-nostdin', '-i', `${BASE}/api/song/${tapeId}`, '-vn', '-f', 'f32le', '-ac', '2', '-ar', String(AC.sampleRate), '-'], { stdio: ['ignore', 'pipe', 'ignore'] });
    const failed = new Promise(d => ff.on('error', () => d(true))), SEC = AC.sampleRate * 8; let left = Buffer.alloc(0);
    const put = d => { const n = d.length / 8 | 0; if (!n) return; const x = AC.createBuffer(2, n, AC.sampleRate), L = new Float32Array(n), R = new Float32Array(n); for (let i = 0; i < n; i++) { L[i] = d.readFloatLE(i * 8); R[i] = d.readFloatLE(i * 8 + 4) } x.copyToChannel(L, 0); x.copyToChannel(R, 1);
      t = Math.max(t, AC.currentTime + .05); const s = play(x, deckIn, t); s.connect(an.engine); sources.add(s); s.onended = () => { sources.delete(s); s.disconnect() }; t += n / AC.sampleRate };
    const read = (async () => { for await (const c of ff.stdout) { left = Buffer.concat([left, c]); while (left.length >= SEC) { put(left.subarray(0, SEC)); left = Buffer.from(left.subarray(SEC)); while (!stop && t - AC.currentTime > 4) await sleep(300) } if (stop) return } put(left) })();
    if (await Promise.race([failed, read.catch(() => {})])) { me.track = { ...r.track, title: 'ffmpeg is not installed, so your own records cannot play' }; await sleep(8000) } // said on the panel, in place of a song
    while (!stop && t > AC.currentTime) await sleep(200);
  } catch (e) { console.error('radio:', e.message); await sleep(2500) } finally { if (tape === me) { me.kill(); tape = null } if (!gone() || !tape) tapeBusy = false } }

// ---- interruptions and callers
// breaking news: everything goes quiet, he says it, and the station comes back up. A warning or a caller goes first
let flash = null; const flashes = [], MAX = ST.find(s => s.id === 'max');
function cutIn(now) {
  if (flash && (alarm || phone.host || flash.end && now > flash.end)) { quiet(flash.src); flash = null; ramp(master.gain, 1, now, .5); setTimeout(() => flash || fader.flash.disconnect(), 900); show(true) }
  if (flash || !flashes.length || alarm || phone.host || target !== null) return;
  const me = flash = { cur: { it: flashes.shift(), t: Infinity }, src: null, end: 0 };
  sound(me.cur.it).then(b => { if (flash !== me) return; if (!b) { me.end = 1e-9; return }
    const h = who().id, t = AC.currentTime + .1; if (H[h].cur) { const more = H[h].cur.it.more; hush(h); H[h].rest = more ? 0 : t + b.duration + 3 } fader.flash.disconnect(); fader.flash.connect(lim); ramp(master.gain, .13, t, .12);
    [0, 7, 12, 12].forEach((n, i) => { const o = AC.createOscillator(), g = gn(0, fader.flash), a = t + i * .13; o.type = 'triangle'; o.frequency.value = 392 * 2 ** (n / 12); o.connect(g); g.gain.setValueAtTime(0, a); g.gain.linearRampToValueAtTime(.2, a + .01); g.gain.exponentialRampToValueAtTime(.001, a + (i === 3 ? .7 : .16)); o.start(a); o.stop(a + .75) });
    me.cur.t = t + .95; me.end = t + .95 + b.duration + .3; me.src = play(b, mic.flash, me.cur.t); show(true) }) }
async function siren(it) {
  alarm = it; quiet(alarmSrc); show(true); const b = await sound(it); if (alarm !== it) return; const t = AC.currentTime + .05;
  for (let i = 0; i < 3; i++) for (const h of [853, 960]) { const o = AC.createOscillator(), g = gn(0, master), a = t + i * .45; o.frequency.value = h; o.connect(g); g.gain.setValueAtTime(0, a); g.gain.linearRampToValueAtTime(.13, a + .005); g.gain.setValueAtTime(.13, a + .3); g.gain.linearRampToValueAtTime(0, a + .32); o.start(a); o.stop(a + .33) }
  if (b) alarmSrc = play(b, mic.alert, t + 1.5) }
const note = t => { phone.note = t; show(true) };
let rec = null; const dirs = new Set(), wipe = d => { rmSync(d, { recursive: true, force: true }); dirs.delete(d) }; process.on('exit', () => dirs.forEach(wipe));
function call() { if (target !== null) { f = target; target = null } let h = who().id; if (h === 'engine') { h = 'colonel'; target = 88.1 } phone.host = h; hush(h); H[h].last = null; note(`You're through to ${WHOM[h]}. Ask anything.`) }
function hang() { if (!phone.host) return; const h = phone.host; phone.turn++; phone.host = null; cut(); for (const i in bed) ramp(bed[i].gain, 1, AC.currentTime, .3); H[h].rest = Math.max(H[h].rest, AC.currentTime + 2); note('') }
async function ask(q) {
  if (!phone.host) call(); const h = phone.host, turn = ++phone.turn, gone = () => turn !== phone.turn || phone.host !== h, w = WHOM[h]; hush(h); H[h].last = null; note(`You: ${q}`); const slow = setTimeout(() => gone() || note(`${w[0].toUpperCase() + w.slice(1)} is thinking it over.`), 4500);
  try { const it = await post('/api/call/' + h, JSON.stringify({ q })); if (gone()) return; const b = await sound(it); if (gone()) return; H[h].ready = { it, b }; speak(h); note(`You: ${q}`) } catch { if (!gone()) note('The line went dead. Try again.') } finally { clearTimeout(slow) } }
// the microphone is open only while the button is held, and the recording is deleted once it has been heard
function cut() { if (rec) { const r = rec; rec = null; r.drop = true; r.p.kill('SIGINT') } }
function hold() {
  if (rec || !phone.host) return; const h = phone.host, dir = mkdtempSync(join(process.env.XDG_RUNTIME_DIR || tmpdir(), 'systemma-fm-')), file = join(dir, 'call.wav'), at = Date.now(); hush(h);
  dirs.add(dir); const p = spawn('pw-record', ['--rate', '16000', '--channels', '1', '--format', 's16', file], { stdio: 'ignore' }), me = rec = { p, drop: false }; let failed = false;
  for (const i in bed) ramp(bed[i].gain, .12, AC.currentTime, .05); note('Talk now. Let go when you are done.'); const max = setTimeout(() => p.kill('SIGINT'), 36000);
  let muted = false; execFile('wpctl', ['get-volume', '@DEFAULT_AUDIO_SOURCE@'], { timeout: 2000 }, (e, o) => { if (!e && /MUTED/.test(o)) { muted = true; if (rec === me) p.kill('SIGINT') } });      // said at once, not after a question into nothing
  p.on('error', () => { failed = true; done() }); p.on('close', () => failed || done());
  async function done() { clearTimeout(max); if (rec === me) rec = null; for (const i in bed) ramp(bed[i].gain, 1, AC.currentTime, .3); let w = null; try { if (existsSync(file)) w = readFileSync(file) } catch {} wipe(dir);
    if (me.drop || phone.host !== h) return; if (muted) return note('Your microphone is muted. Unmute it and hold the button again, or type your question.'); if (failed) return note('No microphone. Type your question instead.'); if (Date.now() - at < 500) return note('Hold the button while you talk.');
    const i = w ? w.indexOf('data') : -1, pcm = i > 0 ? w.subarray(i + 8) : Buffer.alloc(0); if (pcm.length < 8000) return note('No sound from the microphone. Check that it is plugged in, or type your question.'); const n = pcm.length >> 1, d = new Float32Array(n); let peak = 0; for (let j = 0; j < n; j++) { d[j] = pcm.readInt16LE(j * 2) / 32768; peak = Math.max(peak, Math.abs(d[j])) }
    if (peak < .01) return note('The microphone hears nothing. Check that it is the right one and turned up, or type your question.'); const turn = ++phone.turn; note('Putting you on air.');
    try { const x = AC.createBuffer(1, n, 16000); x.copyToChannel(d, 0); play(x, mic.caller, AC.currentTime + .05); const { text } = await post('/api/hear', pcm);
      if (turn !== phone.turn || phone.host !== h) return; if (text) ask(text); else note("Didn't catch that. Hold the button and try again.") } catch { if (turn === phone.turn) note('The line went dead. Try again, or type it.') } } }

// ---- what is on air, told only when it changes
let told = '', loudness = -1; const bins = new Uint8Array(256), mb = v => v >= 1e6 ? (v / 1e6).toFixed(v < 1e7 ? 1 : 0) + ' MB/s' : Math.round(v / 1e3) + ' KB/s';
function said(q) { const it = q.cur ? q.cur.it : q.last, at = q.cur ? AC.currentTime - q.cur.t : 1e9, c = it.cues, t = it.parts && c && c.length === it.parts.length ? it.parts[Math.max(0, c.filter(v => v <= at + .05).length - 1)][1] : it.text; return [t.replace(/\.? ?\.\.\. ?/g, '… '), it.kind === 'advert' ? it.fact : `${it.at}  ${it.fact}`] }
function words(w) {
  if (w.id === 'engine') { const b = `cpu ${Math.round(S.cpu * 100)}%${S.temp != null ? `, ${S.temp}°C` : ''}, network ${mb(S.rx + S.tx)}`;
    if (records && tape && tape.track) return [tape.track.title + (tape.track.artist ? ', by ' + tape.track.artist : ''), b]; if (records && tape && tape.link) return [tape.link.text, b]; if (H.engine.cur) return said(H.engine); return [B.rising ? 'Something big just started. Hold on to a wall.' : CELLAR[B.level], b] }
  const q = H[w.id], music = TUNES[w.id], it = q.cur ? q.cur.it : music || phone.host === w.id ? null : q.last; if (it) return said(q); if (phone.host === w.id) return ['', ''];
  if (music) { const n = Math.floor(Date.now() / 9e4) + w.f * 10 | 0, [x, y] = music; return [`${x[n % x.length]} ${y[(n * 7 + 3) % y.length]}`, `played by your processor, cpu ${Math.round(S.cpu * 100)}%`] } return [w.id === 'null' ? '…' : w.id === 'max' ? 'He is still reading ahead.' : 'Wait for the knock.', ''] }
let last = 0; function show(now) {
  if (!now && Date.now() - last < 90) return; last = Date.now(); const news_ = flash && flash.end > 1, w = news_ ? MAX : who(), [line, fact] = news_ ? said(flash) : words(w);
  const st = JSON.stringify({ f: Math.round(f * 100) / 100, station: w.id, name: w.name, line, fact, speaking: !!((news_ || H[w.id].cur) && !alarm), advert: !news_ && H[w.id].cur?.it.kind === 'advert', flash: !!news_, phone: phone.host, note: phone.note, recording: !!rec, records, songs: S.songs || 0, ears: !!live.ears, alert: alarm && { title: alarm.title, more: alarm.more, test: alarm.kind === 'test' }, met: Object.keys(met) });
  const news = watched ? st : JSON.stringify([w.id, !!news_, !!H[w.id].cur, phone, !!rec, records, alarm && alarm.id, S.songs, live.ears, target === null && Math.round(f * 10)]);      // with nobody looking, only what matters
  if (news !== told) { told = news; process.stdout.write(`{"state":${st}}\n`) }
  if (watched) { let v = 0; const q = news_ ? flash : H[w.id]; if (!alarm && !q.cur?.it.kind?.startsWith('advert') && (q.cur || w.id === 'engine')) { an[news_ ? 'flash' : w.id].getByteFrequencyData(bins); if (w.id === 'engine') { for (let i = 1; i < 5; i++) v += bins[i]; v /= 1020 } else { for (let i = 5; i < 26; i++) v += bins[i]; v = Math.max(0, v / 5355 - .3) * 2.1 } } v = Math.round(clamp(v, 0, 1) * 10) / 10; if (v !== loudness) { loudness = v; say({ level: v }) } } }

const DO = {
  set(m) { if ('f' in m) f = clamp(m.f, LO, HI); if ('vol' in m) DO.volume({ v: m.vol }); if ('records' in m) records = !!m.records; for (const s of m.met || []) met[s] = 1 },
  tune(m) { target = clamp(m.f, LO, HI); if (m.now) { f = target; target = null } }, step(m) { const at = target ?? f, l = m.d > 0 ? ST.filter(s => s.f > at + .2) : ST.filter(s => s.f < at - .2); target = (l.length ? m.d > 0 ? l[0] : l[l.length - 1] : m.d > 0 ? ST[0] : ST[ST.length - 1]).f },
  volume(m) { vol = clamp(m.v, 0, 1); ramp(out.gain, vol ** 1.6, AC.currentTime, .04) }, watch(m) { watched = !!m.v; loudness = -1 }, call, hang, ask(m) { const q = String(m.q || '').trim().slice(0, 400); if (q) ask(q) }, hold, release() { rec && rec.p.kill('SIGINT') },
  records(m) { if (!!m.v === records) return; records = !!m.v; hush('engine'); H.engine.rest = AC.currentTime + 90; eject() }, ok() { alarm = null; quiet(alarmSrc) }, again() { alarm && siren(alarm) }, alert(m) { siren(m.it) } };
createInterface({ input: process.stdin }).on('line', l => { try { const m = JSON.parse(l); if (Object.hasOwn(DO, m.do)) DO[m.do](m); show(true) } catch (e) { console.error('radio:', e) } }).on('close', () => { cut(); eject(); process.exit() });
DO.volume({ v: vol }); feed(); setInterval(run, 40);
