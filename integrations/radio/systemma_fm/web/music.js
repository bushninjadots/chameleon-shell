// The band. Nothing here is recorded: every note is made as it plays, and the machine decides which.
// cpu = how hard the band plays, cores = the tune, network = how busy the tune is, disk = hats and clicks, heat = tape wobble and dirt.
function Band(desk) {
  // Every note is a handful of parts. Once its last sound has ended they are all unplugged: parts left in place are worked
  // out for ever, and a station that has played for ten minutes would need a whole processor core.
  let note = null, wob = null;
  const part = make => (...a) => { const n = desk[make](...a); if (note) note.parts.push(n); return n };
  const source = make => (...a) => { const n = desk[make](...a), own = note; if (own) { own.parts.push(n); own.left++; n.addEventListener('ended', () => { if (!--own.left) unplug(own) }) } return n };
  const unplug = own => { for (const p of own.bent) wob.disconnect(p); for (const n of own.parts) n.disconnect(); own.parts = own.bent = [] };
  const ac = { sampleRate: desk.sampleRate, get currentTime() { return desk.currentTime }, createOscillator: source('createOscillator'), createBufferSource: source('createBufferSource') };
  for (const k of ['createGain', 'createBiquadFilter', 'createWaveShaper', 'createStereoPanner', 'createConvolver', 'createDelay', 'createBuffer']) ac[k] = k === 'createBuffer' ? (...a) => desk.createBuffer(...a) : part(k);
  const SR = ac.sampleRate, hz = n => 440 * 2 ** ((n - 69) / 12), rnd = Math.random, clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
  const m = { cpu: .1, cores: [.1, .2, .1, .3], net: 0, disk: 0, heat: 0 };            // smoothed readings
  const G = (v, to) => { const g = ac.createGain(); g.gain.value = v; to && g.connect(to); return g };
  const F = (type, f, q, to) => { const b = ac.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; to && b.connect(to); return b };
  const buf = (sec, fn, ch = 1) => { const b = ac.createBuffer(ch, sec * SR | 0, SR); for (let c = 0; c < ch; c++) { const d = b.getChannelData(c); for (let i = 0; i < d.length; i++) d[i] = fn(i / SR, c, i) } return b };
  const curve = k => { const c = new Float32Array(1025); for (let i = 0; i < 1025; i++) { const x = i / 512 - 1; c[i] = Math.tanh(x * k) / Math.tanh(k) } return c };
  const dirt = (k, to) => { const w = ac.createWaveShaper(); w.curve = curve(k); w.oversample = '2x'; to && w.connect(to); return w };

  // ---- drums, drawn once into memory
  let hp = 0, lp = 0; const noise = () => rnd() * 2 - 1, high = x => { lp += (x - lp) * .35; return x - lp };
  const D = {
    kick: buf(.34, t => Math.tanh((Math.sin(6.283 * (47 * t + 9.5 * (1 - Math.exp(-t * 34)))) * Math.exp(-t * 11) + (t < .004 ? noise() * .5 : 0)) * 1.9) * .92),
    snare: buf(.26, t => Math.tanh((high(noise()) * .95 * Math.exp(-t * 19) + Math.sin(6.283 * (186 * t + 3 * (1 - Math.exp(-t * 60)))) * .75 * Math.exp(-t * 27)) * 1.7) * .8),
    rim: buf(.07, t => (Math.sin(6.283 * 1720 * t) + Math.sin(6.283 * 830 * t)) * .4 * Math.exp(-t * 90)),
    hat: buf(.06, t => high(high(noise())) * Math.exp(-t * 85)),
    open: buf(.28, t => high(high(noise())) * Math.exp(-t * 13) * .8),
    ride: buf(.5, t => ([5230, 6110, 7390, 8210].reduce((a, f) => a + Math.sign(Math.sin(6.283 * f * t)), 0) * .06 + high(noise()) * .22) * Math.exp(-t * 9)),
    shake: buf(.09, t => high(noise()) * Math.sin(Math.min(1, t / .035) * 1.57) * Math.exp(-Math.max(0, t - .03) * 60) * .8),
    crash: buf(2.4, t => high(noise()) * Math.exp(-t * 2.1) * .7),
    crackle: buf(5, () => rnd() < .00035 ? noise() * .8 : noise() * .006),
    air: buf(3, noise) };
  const room = ac.createConvolver(); room.buffer = buf(2.6, (t, c) => noise() * Math.exp(-t * 2.5) * Math.min(1, t / .012), 2);

  // ---- one mixer per programme
  const mk = () => { const out = G(1), dry = G(1, out), wet = G(.5), pump = G(1, dry), echo = ac.createDelay(1), fb = G(.42), tone = F('lowpass', 2600, .3); const r = ac.createConvolver(); r.buffer = room.buffer;
    wet.connect(r).connect(out); echo.connect(tone).connect(fb).connect(echo); const pan = ac.createStereoPanner(); pan.pan.value = .35; tone.connect(pan).connect(out); tone.connect(wet); return { out, dry, wet, pump, echo, on: false, next: 0, step: 0 } };
  const P = { engine: mk(), colonel: mk(), gail: mk(), null: mk(), dub: mk(), hop: mk(), talk: mk(), synth: mk(), max: mk() }; P.dub.out.gain.value = .72;
  const hit = (p, b, t, v, rate = 1, pan = 0, send = 0) => { if (v < .004) return; const s = ac.createBufferSource(); s.buffer = b; s.playbackRate.value = rate; const g = G(v), q = ac.createStereoPanner(); q.pan.value = pan; s.connect(g).connect(q).connect(p.dry); if (send) { const w = G(send, p.wet); g.connect(w) } s.start(t) };
  const duck = (p, t, d) => { const g = p.pump.gain; g.cancelScheduledValues(t); g.setTargetAtTime(1 - d, t, .004); g.setTargetAtTime(1, t + .05, .075) };
  const wobble = ac.createOscillator(); wob = G(0); wobble.frequency.value = .7; wobble.connect(wob); wobble.start();
  const osc = (type, f, t, end, to, det = 0) => { const o = ac.createOscillator(); o.type = type; o.frequency.value = f; o.detune.value = det; wob.connect(o.detune); if (note) note.bent.push(o.detune); o.connect(to); o.start(t); o.stop(end); return o };

  function pad(p, notes, t, len, bright, vol) { const lo = F('lowpass', 300, .5), g = G(0, p.pump), s = G(.5, p.wet); lo.connect(g); g.connect(s); lo.frequency.setValueAtTime(240, t); lo.frequency.linearRampToValueAtTime(bright, t + len * .55); lo.frequency.linearRampToValueAtTime(bright * .5, t + len + .8);
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol, t + Math.min(.9, len * .3)); g.gain.setValueAtTime(vol, t + len); g.gain.linearRampToValueAtTime(0, t + len + 1);
    notes.forEach((n, i) => { for (const d of [-7, 8]) { const q = ac.createStereoPanner(); q.pan.value = d / 12 * (i % 2 ? 1 : -1); q.connect(lo); osc('sawtooth', hz(n), t, t + len + 1.05, q, d + i) } }) }
  function keys(p, n, t, v, len = 1.1, bell = 2) { const g = G(0, p.pump), s = G(.4, p.wet), c = osc('sine', hz(n), t, t + len + .1, g), mod = G(0); osc('sine', hz(n) * bell, t, t + len + .1, mod); mod.connect(c.frequency); mod.gain.setValueAtTime(hz(n) * v * 5, t); mod.gain.exponentialRampToValueAtTime(1, t + .4);
    g.connect(s); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + .006); g.gain.exponentialRampToValueAtTime(.0008, t + len) }
  function pluck(p, n, t, v, open, pan) { const lo = F('lowpass', open, 3), g = G(0), q = ac.createStereoPanner(); q.pan.value = pan; lo.connect(g).connect(q).connect(p.pump); const e = G(.42, p.echo); q.connect(e); osc('triangle', hz(n), t, t + .5, lo); osc('sawtooth', hz(n), t, t + .5, lo, 9);
    lo.frequency.setValueAtTime(open, t); lo.frequency.exponentialRampToValueAtTime(260, t + .28); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + .003); g.gain.exponentialRampToValueAtTime(.0008, t + .42) }
  function bass(p, n, t, len, kind, v) { const g = G(0, p.pump); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(v, t + .008); g.gain.setValueAtTime(v, t + len * .8); g.gain.linearRampToValueAtTime(0, t + len); osc('sine', hz(n), t, t + len + .02, g);
    if (kind) { const h = F('highpass', 85, .5, g), d = dirt(kind > 1 ? 2.6 + m.heat * 3 : 1.4, G(kind > 1 ? .34 : .26, h)), lo = F('lowpass', 200, kind > 1 ? 5 : 1.5, d); for (const c of kind > 1 ? [-17, 0, 16] : [-5, 5]) osc('sawtooth', hz(n + 12 * (kind > 1 ? 0 : 1)), t, t + len + .02, lo, c);
      if (kind > 1) { lo.frequency.setValueAtTime(260, t); lo.frequency.linearRampToValueAtTime(700 + 1100 * m.cpu, t + len * .5); lo.frequency.linearRampToValueAtTime(230, t + len) } else { lo.frequency.setValueAtTime(900, t); lo.frequency.exponentialRampToValueAtTime(180, t + .25) } } }
  function siren(p, t, len) { // the sound every pirate station has on a string round its neck
    const g = G(0, F('bandpass', 900, .8, p.dry)), o = ac.createOscillator(), l = ac.createOscillator(), a = G(230), e = G(.7, p.echo); o.type = 'square'; o.frequency.value = 640; l.frequency.setValueAtTime(5.5, t); l.frequency.linearRampToValueAtTime(1.4, t + len); l.connect(a).connect(o.frequency); o.connect(g); g.connect(e); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.05, t + .03); g.gain.setValueAtTime(.05, t + len * .55); g.gain.linearRampToValueAtTime(0, t + len); o.start(t); l.start(t); o.stop(t + len + .05); l.stop(t + len + .05) }
  function riser(p, t, len) { const s = ac.createBufferSource(); s.buffer = D.air; s.loop = true; const b = F('bandpass', 400, 1.4), g = G(0, p.dry); s.connect(b).connect(g); g.connect(G(.5, p.wet)); b.frequency.setValueAtTime(350, t); b.frequency.exponentialRampToValueAtTime(7000, t + len); g.gain.setValueAtTime(.001, t); g.gain.exponentialRampToValueAtTime(.3, t + len * .97); g.gain.linearRampToValueAtTime(0, t + len); s.start(t); s.stop(t + len + .01) }

  // ---- harmony. Semitones above the key, voiced so that each chord moves only a little from the last
  const SONGS = [
    [[0, [7, 12, 14, 15, 19]], [0, [7, 12, 15, 17, 19]], [1, [8, 12, 13, 17, 20]], [0, [7, 10, 14, 15, 19]]],
    [[0, [7, 10, 12, 15, 19]], [-4, [8, 12, 14, 15, 19]], [1, [8, 12, 13, 15, 20]], [-5, [7, 8, 11, 14, 17]]],
    [[0, [7, 12, 14, 15, 22]], [5, [8, 12, 14, 17, 20]], [0, [7, 10, 14, 15, 19]], [1, [8, 12, 13, 17, 19]]],
    [[-4, [8, 12, 15, 19, 20]], [-5, [7, 11, 14, 17, 20]], [0, [7, 12, 14, 15, 19]], [0, [6, 12, 15, 18, 21]]]];
  const SCALE = [0, 1, 3, 7, 8, 12, 13, 15, 19, 20], day = Math.floor(Date.now() / 864e5), key = 40 + [0, 1, -3, 2, -1, -2, 3][day % 7];
  let song = SONGS[day % 4], level = 0, want = 0, dropAt = -1, motif = [];
  const compose = () => { // the tune is read off the cores, then repeated so it can be remembered
    const c = m.cores; motif = [...Array(32)].map((_, i) => { const v = c[(i * 3 + (i >> 3)) % c.length], strong = i % 4 === 0; return rnd() < (strong ? .5 : .2) + m.net * .45 ? clamp(Math.floor((v * .75 + rnd() * .3) * SCALE.length), 0, SCALE.length - 1) : -1 }); for (let i = 16; i < 24; i++) motif[i] = motif[i - 16] };

  const BAR = 16, S16 = 60 / 168 / 4;
  function engine(p, st, t) {
    const s = st % BAR, bar = Math.floor(st / BAR), e = m.cpu, beat = S16;
    if (s === 0) {
      want = e < .16 ? 0 : e < .42 ? 1 : e < .7 ? 2 : 3;
      if (bar % 32 === 0) song = SONGS[(day + bar / 32) % 4]; if (bar % 16 === 0) compose();
      if (dropAt === bar) { level = 3; hit(p, D.crash, t, .32, 1, .1, .3); dropAt = -1; siren(p, t, 5) }
      else if (level === 3 && bar % 24 === 23) siren(p, t, 2.5);
      else if (dropAt < 0) { if (want === 3 && level < 3) { const wait = 4 - bar % 2; dropAt = bar + wait; level = Math.max(level, 2); riser(p, t, wait * BAR * beat) } else if (want < level && bar % 2 === 0) level--; else if (want > level && want < 3 && bar % 2 === 0) level = want }
    }
    const lift = dropAt > 0 ? dropAt - bar : 0, [root, ch] = song[Math.floor(bar / 4) % 4], hush = lift === 1 && s >= 12;
    if (s === 0 && bar % 4 === 0) pad(p, ch.map(n => key + n + (level === 0 ? 0 : 0)), t, 4 * BAR * beat, [520, 700, 1000, 1400][level], [.075, .062, .05, .04][level]);
    if (level < 3 && !lift && (s === 0 && bar % 2 === 0 || s % 2 === 0 && rnd() < [.06, .1, .06][level])) { const k = key + 12 + ch[rnd() * ch.length | 0]; keys(p, k, t + rnd() * .012, .06 + rnd() * .05, 1.6, rnd() < .25 ? 3 : 2) }
    const n = motif[(st >> (level < 2 ? 1 : 0)) % 32]; if (n >= 0 && (level >= 2 || s % 2 === 0) && !hush) pluck(p, key + 12 + SCALE[n] + (level === 3 ? 12 : 0), t, [.045, .06, .06, .05][level], 600 + 1900 * e + 700 * m.net, ((st * 5) % 7 - 3) / 5);
    // bass
    const B = key - 12 + root + (root < -3 ? 12 : 0), end = bar % 4 === 3;
    if (level === 1 && !hush) { if (s === 0) bass(p, B, t, beat * 7, 0, .30); if (s === 10) bass(p, B, t, beat * 4, 0, .24); if (end && s === 14) bass(p, B + 7, t, beat * 2, 0, .2) }
    if (level === 2 && !hush) { if ([0, 3, 6, 10, 12].includes(s)) bass(p, B + (s === 12 ? 12 : 0), t, beat * 2.4, 1, .25) }
    if (level === 3) { if (s === 0) bass(p, B, t, beat * 6, 2, .30); if (s === 6 && bar % 2) bass(p, B + 3, t, beat * 3, 2, .26); if (s === 10) bass(p, B + (end ? 7 : 0), t, beat * 5, 2, .28) }
    // drums
    const K = v => { hit(p, D.kick, t, v); duck(p, t, level === 3 ? .55 : .4) }, SN = (v, r = 1) => hit(p, D.snare, t, v, r, 0, .13);
    if (lift === 1) { if (s < 12 && (s % 2 === 0 || s > 7)) SN(.12 + s * .022, 1 + s * .02) }
    else if (level === 1 || level === 2) { if (s === 0 || (s === 10 && bar % 2) || (level === 2 && s === 6)) K(.5); if (s === 8) SN(.34); if (s === 15 && rnd() < .3) SN(.07); if (s % 4 === 2 || (level === 2 && s % 2 === 0)) hit(p, D.hat, t + (s % 4 === 2 ? .008 : 0), .10 + rnd() * .05, 1, .25); if (level === 2 && s === 14) hit(p, D.open, t, .08, 1, .25) }
    else if (level === 3) { const v = bar % 4; if (s === 0 || s === 10 || (v === 1 && s === 7) || (v === 3 && s === 2)) K(.62); if (s === 4 || s === 12) SN(.5); if ((s === 7 || s === 9 || s === 15) && rnd() < .55) SN(.09, 1.06); if (v === 3 && s === 14) SN(.24, .94); hit(p, D.hat, t, s % 2 ? .05 : .11, 1 + rnd() * .06, .2); if (s % 4 === 2) hit(p, D.ride, t, .10, 1, -.3) }
    if (rnd() < m.disk * .55) { hit(p, rnd() < .5 ? D.rim : D.hat, t + (rnd() < .4 ? beat / 2 : 0), .05 + .09 * m.disk, .8 + rnd() * .8, rnd() * 1.6 - .8, .25) }
    return S16;
  }
  function colonel(p, st, t) { // a hotel bar, long after closing
    const s = st % 12, bar = Math.floor(st / 12), len = 60 / 66 / 3, [root, ch] = song[Math.floor(bar / 2) % 4];
    if (s === 0 && bar % 2 === 0) { ch.slice(0, 4).forEach((n, i) => keys(p, key + n, t + i * .035, .075, 4.5, 1)); pad(p, ch.slice(1, 4).map(n => key + n - 12), t, 24 * len, 600, .018) }
    if (s === 0 || (s === 9 && bar % 2)) bass(p, key - 12 + root + (root < -3 ? 12 : 0) + (s ? 1 : 0), t, len * 5, 0, .17);
    if (s === 3 || s === 9) hit(p, D.shake, t, .10, .5, .1, .5); if (s % 3 === 0 || s % 3 === 2) hit(p, D.ride, t, s % 3 ? .022 : .035, .8, -.2, .2);
    if (s % 3 !== 1 && rnd() < .13) keys(p, key + 24 + SCALE[rnd() * 7 | 0], t, .05, 2, 2); if (st % 60 === 0) hit(p, D.crackle, t, .30); return len }
  function gail(p, st, t) { // somebody else's dub, through a wall
    const s = st % 16, bar = Math.floor(st / 16), len = 60 / 72 / 4 / 2 * 2, [root, ch] = song[bar % 4], B = key - 12 + root + (root < -3 ? 12 : 0);
    if (s === 0 || (s === 10 && bar % 2)) { hit(p, D.kick, t, .36, .92); duck(p, t, .35) } if (s === 8) { hit(p, D.rim, t, .16, .8, .1, .9); hit(p, D.snare, t, .10, .8, 0, .7) }
    if (s === 0) bass(p, B, t, len * 5, 0, .30); if (s === 6) bass(p, B, t, len * 2, 0, .24); if (s === 11) bass(p, B + (bar % 2 ? 7 : 1), t, len * 4, 0, .24);
    if (s % 4 === 2) { ch.slice(1, 4).forEach((n, i) => pluck(p, key + n, t + i * .003, .03, 900, i * .4 - .4)) } if (s % 2 === 0) hit(p, D.shake, t, s % 4 ? .07 : .03, .8, .3); if (st % 96 === 0) hit(p, D.crackle, t, .4); return len }
  // ---- 91.4: slow dub. The network throws the echoes, the processor decides how many hands are playing
  let riddim = [], tune = [];
  function dub(p, st, t) {
    const s = st % 16, bar = Math.floor(st / 16), len = 60 / 70 / 4, sw = s % 2 ? len * .12 : 0, ch = [[0, [12, 15, 19]], [0, [12, 15, 19]], [5, [12, 17, 20]], [-2, [14, 17, 22]]][Math.floor(bar / 2) % 4], B = key - 12 + ch[0] + (ch[0] < -3 ? 12 : 0), part = Math.floor(bar / 8) % 4, stripped = part === 2;
    if (st % 256 === 0) { const c = m.cores; riddim = [0, 3, 6, 8, 11, 14].map((q, i) => [q, [0, 7, 0, 3, 5, 7, -2][Math.floor((c[i % c.length] * 5 + rnd() * 2)) % 7]]); riddim[0][1] = 0 }
    if (s === 8) { hit(p, D.kick, t, .5, .95); duck(p, t, .3); hit(p, D.rim, t, .22, 1, .05, .35) } if (s === 0 && part === 3) hit(p, D.kick, t, .34, .95);
    if (!stripped || bar % 4 === 0) for (const [q, n] of riddim) if (q === s) bass(p, B + n, t + sw, len * 2.6, 0, .36);
    if (s === 4 || s === 12) ch[1].forEach((n, i) => { const g = G(0, p.dry), h = F('bandpass', 1300, .8, g); osc('square', hz(key + 12 + n), t, t + .12, h, i * 4); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.05, t + .004); g.gain.exponentialRampToValueAtTime(.0008, t + .11); if (rnd() < .12 + m.net * .5) g.connect(G(.9, p.echo)) });
    if (s % 4 === 2 && !stripped) ch[1].forEach(n => keys(p, key + n, t + sw, .022, .16, 1)); if (s % 2 === 0) hit(p, D.hat, t + sw, s % 4 ? .10 : .05, .9, .3, .1);
    if (s === 12 && bar % 4 === 3) { hit(p, D.snare, t, .26, .85, 0, .9); const e = ac.createBufferSource(); e.buffer = D.snare; e.connect(G(.5, p.echo)); e.start(t) }
    if (bar % 8 < 4 && [0, 6, 10].includes(s) && rnd() < .5) { const n = key + 24 + [0, 3, 5, 7, 10][rnd() * 5 | 0], g = G(0, p.pump); g.connect(G(.7, p.echo)); for (const d of [-6, 6]) osc('square', hz(n), t, t + .5, F('lowpass', 1500, 1, g), d); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.022, t + .03); g.gain.linearRampToValueAtTime(0, t + .45) }
    if (st % 512 === 384) siren(p, t, 4); if (st % 96 === 0) hit(p, D.crackle, t, .35); return len }

  // ---- 98.0: a dusty loop and hard drums. The chop order comes off the cores
  let chop = [];
  function hop(p, st, t) {
    const s = st % 16, bar = Math.floor(st / 16), len = 60 / 88 / 4, sw = s % 2 ? len * .24 : 0, T = t + sw, part = Math.floor(bar / 8) % 4, tag = bar % 8 === 7, ch = [[0, [12, 15, 19, 22]], [-4, [12, 15, 19, 20]], [5, [12, 15, 17, 20]], [-5, [11, 14, 17, 20]]];
    if (st % 256 === 0) { const c = m.cores; chop = [0, 3, 6, 10, 13].map((q, i) => [q, Math.floor((c[(i * 2) % c.length] + rnd() * .4) * 5) % 4]) }
    const now = ch[Math.floor(bar / 1) % 4], B = key - 12 + now[0] + (now[0] < -3 ? 12 : 0);
    if (!(tag && s >= 8)) { if (s === 0 || s === 10 || (s === 7 && bar % 2) || (s === 3 && rnd() < .2 * (1 + m.cpu))) { hit(p, D.kick, T, .62, .88); duck(p, T, .45) } if (s === 4 || s === 12) { hit(p, D.snare, T + .008, .46, .82, 0, .10); hit(p, D.rim, T, .10, .7) } if (s % 2 === 0) hit(p, D.hat, T, s % 4 ? .13 : .08, .85, .15); if (s === 14 && bar % 2) hit(p, D.open, T, .08, .8, .15) }
    else if (s % 2 === 0 && s < 14) hit(p, D.snare, T, .12 + s * .015, .9 + s * .03);
    for (const [q, v] of chop) if (q === s && part !== 2) { const n = now[1]; [n[v], n[(v + 1) % 4], n[(v + 2) % 4] - 12].forEach((x, i) => keys(p, key + x, T + i * .004, .075, .7, i ? 1 : 2)) }
    if (part === 2 && s % 4 === 0) keys(p, key + 12 + now[1][s / 4], T, .07, 1, 3);
    if (s === 0) bass(p, B, T, len * 3.6, 0, .36); if (s === 10) bass(p, B, T, len * 2, 0, .3); if (s === 13 && bar % 2) bass(p, B + 7, T, len * 2, 0, .24);
    if (rnd() < m.disk * .3) hit(p, D.crash, T, .05, 2.5 + rnd() * 2, rnd() * 2 - 1); if (st % 64 === 0) hit(p, D.crackle, t, .7); return len }

  // ---- 107.5: the motorway at night. Processor speed is road speed
  function synth(p, st, t) {
    const s = st % 16, bar = Math.floor(st / 16), len = 60 / 94 / 4, e = m.cpu, ch = [[0, [12, 15, 19, 24]], [-4, [12, 15, 20, 24]], [3, [10, 15, 19, 22]], [-2, [10, 14, 17, 22]]][Math.floor(bar / 2) % 4], B = key - 12 + ch[0] + (ch[0] < -3 ? 12 : 0), part = Math.floor(bar / 8) % 4, full = part > 0;
    if (s === 0 && bar % 2 === 0) pad(p, ch[1].map(n => key + n), t, 32 * len, 1300 + 900 * e, .05);
    if (full && s % 2 === 0) bass(p, B + (s % 4 === 2 ? 12 : 0), t, len * 1.5, 1, .22); if (!full && s === 0) bass(p, B, t, len * 14, 0, .22);
    if (e > .35 || s % 2 === 0) pluck(p, key + 12 + ch[1][(st * 3) % 4] + (s % 8 > 5 ? 12 : 0), t, .034, 1200 + 2400 * e, Math.sin(st * .4) * .7);
    if (full) { if (s === 0 || s === 8) { hit(p, D.kick, t, .5); duck(p, t, .4) } if (s === 4 || s === 12) { hit(p, D.snare, t, .36, .72, 0, .55); hit(p, D.snare, t, .16, 1.1) } if (s % 2 === 0) hit(p, D.hat, t, s % 4 ? .08 : .05, 1.1, .25) }
    if (st % 128 === 0) tune = [...Array(4)].map((_, i) => [i * 8 + [0, 2, 4][rnd() * 3 | 0], [0, 3, 5, 7, 10, 12][Math.floor((m.cores[i % m.cores.length] + rnd() * .6) * 4) % 6]]);
    if (part !== 2) for (const [q, n] of tune) if (st % 64 === q) { const g = G(0, p.pump), L = len * 7; g.connect(G(.6, p.echo)); const lo = F('lowpass', 2100, 1, g); for (const d of [-8, 7]) { const o = osc('sawtooth', hz(key + 24 + n), t, t + L + .3, lo, d); o.frequency.setValueAtTime(hz(key + 24 + n - 2), t); o.frequency.exponentialRampToValueAtTime(hz(key + 24 + n), t + .09) } g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.042, t + .05); g.gain.setValueAtTime(.042, t + L * .7); g.gain.linearRampToValueAtTime(0, t + L + .25) }
    return len }

  function talk(p, st, t) { // a studio with bad wiring, and a sting now and then
    if (st % 40 === 0) { const g = G(0, p.dry); for (const [f, v] of [[50, 1], [100, .5], [150, .3], [2150, .012]]) { osc('sine', f, t, t + 10.5, G(v, g)) } g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.022, t + .4); g.gain.setValueAtTime(.022, t + 10); g.gain.linearRampToValueAtTime(0, t + 10.5); hit(p, D.crackle, t, .16) }
    if (st % 160 === 8) [0, 3, 7, 10, 13].forEach((n, i) => keys(p, key + 12 + n, t + i * .11, .05, 1.6, 3)); return .25 }
  // ---- 96.4: under the news. A clock that never stops, a teleprinter fed by the network, and a sting on the hour of nothing
  function desk964(p, st, t) {
    const s = st % 16, bar = Math.floor(st / 16), len = 60 / 116 / 4, ch = [[0, [12, 15, 19]], [0, [12, 14, 19]], [-4, [12, 15, 20]], [-2, [14, 17, 22]]][Math.floor(bar / 2) % 4], B = key - 12 + ch[0] + (ch[0] < -3 ? 12 : 0);
    if (s % 2 === 0) bass(p, B + (s % 8 === 6 ? 12 : 0), t, len * 1.3, 1, .13); if (s === 0 && bar % 2 === 0) pad(p, ch[1].map(n => key + n), t, 32 * len, 900, .035);
    if (s % 4 === 0) hit(p, D.hat, t, s ? .07 : .11, 1.2, .2); if (s === 0) { hit(p, D.kick, t, .34, .9); duck(p, t, .25) } if (s === 8) hit(p, D.rim, t, .10, .9, -.2, .3);
    if (rnd() < .10 + m.net * .5) hit(p, D.rim, t + rnd() * len * .6, .025 + rnd() * .02, 1.9 + rnd() * .5, .5, .1);
    if (bar % 16 === 0 && [0, 3, 6, 8].includes(s)) [0, 7].forEach(n => keys(p, key + 24 + [0, 0, 3, 7][[0, 3, 6, 8].indexOf(s)] - n, t, .06, 1.3, 3)); if (st % 256 === 0) hit(p, D.crash, t, .10, 1.1, 0, .4);
    return len }

  const MORSE = ['-----', '.----', '..---', '...--', '....-', '.....', '-....', '--...', '---..', '----.']; let word = '';
  function nobody(p, st, t) { // a drone, and the time of day sent in Morse
    if (st % 90 === 0) { const c = song[rnd() * 4 | 0]; pad(p, [c[0], c[0] + 7, c[1][1] - 12].map(n => key + n), t, 9, 380, .05) }
    if (!word && st % 150 === 20) word = new Date().toTimeString().slice(0, 5).replace(':', '').split('').map(d => MORSE[+d].split('').join(' ')).join('   ');
    const u = .1; if (word) { const c = word[0]; word = word.slice(1); if (c !== ' ') { const L = c === '-' ? u * 2.4 : u * .9, g = G(0, F('bandpass', 700, 4, p.dry)); g.connect(G(.8, p.wet)); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.035, t + .006); g.gain.setValueAtTime(.035, t + L); g.gain.linearRampToValueAtTime(0, t + L + .01); osc('sine', 700, t, t + L + .02, g); return L + u } } return u }

  const PLAY = { engine, colonel, gail, null: nobody, dub, hop, talk, synth, max: desk964 }; compose();
  return { out: Object.fromEntries(Object.entries(P).map(([k, p]) => [k, p.out])), get level() { return level }, get rising() { return dropAt > 0 }, m,
    feel(r) { const a = (k, v, up, dn) => m[k] += (v - m[k]) * (v > m[k] ? up : dn); a('cpu', r.cpu, .3, .12); a('net', clamp(Math.log10(1 + (r.rx + r.tx) / 3e4) / 3), .5, .2); a('disk', clamp(Math.log10(1 + (r.read + r.write) / 3e5) / 2.6), .5, .25); a('heat', clamp(((r.temp ?? 45 + 35 * r.cpu) - 55) / 38), .1, .1); m.cores = r.cores; wob.gain.setTargetAtTime(2 + 26 * m.heat ** 2, ac.currentTime, .5) },
    // call often; books notes a little ahead of time, only for programmes that can be heard
    tick(heard, ahead = .16) { for (const k in P) { const p = P[k]; if (!heard[k]) { p.on = false; continue } if (!p.on) { p.on = true; p.next = ac.currentTime + .05; if (k !== 'engine') p.step = 0; else p.step = Math.ceil(p.step / 64) * 64 } if (p.next < ac.currentTime - .3) p.next = ac.currentTime + .03; let guard = 0; while (p.next < ac.currentTime + ahead && guard++ < 4000) { note = { parts: [], bent: [], left: 0 }; try { p.next += PLAY[k](p, p.step++, p.next) } finally { if (!note.left) unplug(note); note = null } } } } };
}
