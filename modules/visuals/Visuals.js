.pragma library

// Visuals — pure helpers for the visualiser screen (modules/visuals/): its looks, what the sound does to them, their
// colours and how large they are drawn. Checked by tools/visuals-check.mjs.

// bend: it is made from its own last picture (visuals-<id>-bend.frag), then drawn by visuals-<id>.frag.
// item: an item of its own (modules/visuals/VisualsLayer.qml); it also takes the pointer
// grains: drawn as a sheet of ink grains (visuals-storm.vert)
var LOOKS = [
    { id: "tunnel", name: "Deep tunnel", bend: true },
    { id: "silk", name: "Silk smoke", bend: true },
    { id: "kaleido", name: "Kaleidoscope", bend: true },
    { id: "metal", name: "Liquid metal" },
    { id: "fractal", name: "Fractal echo", bend: true },
    { id: "nova", name: "Supernova", bend: true },
    { id: "lightning", name: "Lightning" },
    { id: "skull", name: "Skull", item: true },
    { id: "storm", name: "Grain storm", grains: true }
]
function look(id) { return LOOKS.find(function (l) { return l.id === id }) || LOOKS[0] }
function looks(noInk) { return LOOKS.filter(function (l) { return !(noInk && l.grains) }) }
// the look `by` places further on, round the end
function step(id, by, noInk) {
    var all = looks(noInk), at = all.findIndex(function (l) { return l.id === id })
    return all[(((at < 0 ? 0 : at + by) % all.length) + all.length) % all.length].id
}

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function smooth(t) { t = clamp(t, 0, 1); return t * t * (3 - 2 * t) }

// ── sound ── twelve bands that jump up and fall slowly, a clock that runs with the loudness, the time since a beat.
// Calm: slower, softer, and no beats.
function rest() { return { bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], time: 20, beat: 9, usual: 0, low: 0, loud: 0 } }
function hear(s, levels, dt, calm) {
    var bands = s.bands.map(function (was, i) {
        var to = Math.pow(clamp(Number((levels || [])[i]) || 0, 0, 1), 1.5) * (calm ? 0.55 : 1)
        return was + (to - was) * Math.min(1, dt * (calm ? 3 : to > was ? 28 : 9))
    })
    var bass = Math.max(bands[0], bands[1]), loud = bands.reduce(function (a, b) { return a + b }, 0) / 12
    var hit = !calm && s.beat > 0.28 && bass > 0.3 && bass > s.usual * 1.25 + 0.05
    return {
        bands: bands, low: (bands[0] + bands[1] + bands[2]) / 3, loud: loud,
        time: (s.time + dt * (calm ? 0.35 : 0.55 + 0.9 * loud)) % 3600,
        beat: hit ? 0 : Math.min(9, s.beat + dt),
        usual: s.usual + (bass - s.usual) * Math.min(1, dt * 5)
    }
}

// ── colour ── the wallpaper's own inks as light on black: a dark or pale one is made to glow; grey stays grey
function vivid(h, s, l) { return { h: Math.max(0, h), s: s < 0.12 ? s : clamp(s, 0.6, 1), l: clamp(l, 0.52, 0.66) } }
// "all colours": three that lie a third apart and go round the wheel together, once in 50 s
function wheel(t, i) { return { h: (((t * 0.02 + i / 3) % 1) + 1) % 1, s: 1, l: 0.59 } }

// ── size ── the picture that is bent again and again has the screen's shape and about 0.42 megapixels, so its trails are
// as long on every screen. What is shown is drawn at most this many megapixels large, and stretched from there.
function trail(w, h, pixels) { var k = Math.sqrt((pixels || 420000) / Math.max(1, w * h)); return { w: Math.max(2, Math.round(w * k)), h: Math.max(2, Math.round(h * k)) } }
function drawn(w, h, ratio, light) {
    var k = Math.min(Math.max(0.5, ratio || 1), Math.sqrt((light ? 0.92e6 : 2.1e6) / Math.max(1, w * h)))
    return { w: Math.max(2, Math.round(w * k)), h: Math.max(2, Math.round(h * k)) }
}
// the opening circle's last radius: the far corner
function reach(x, y, w, h) { return Math.hypot(Math.max(x, w - x), Math.max(y, h - y)) + 2 }
