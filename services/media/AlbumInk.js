.pragma library
// AlbumInk — what the album cover in ink is doing: whether it should be there, how far it has gathered, which of its two pictures
// it shows and how far one has turned into the other, and what the song has worn away. Pure: no Qt, so
// tools/album-ink-check.mjs can run it. modules/sleeper/AlbumInkFigure.qml steps it; components/shaders/album-ink.vert draws it.

var STAYS = ["song", "while", "wear", "call"], SWAPS = ["turn", "leave"], WAYS = ["ash", "player", "smoke"], SHAPES = ["cover", "record", "torn"]
var MESH = 8000                    // grains in one mesh (components/shaders/grain.glsl allows 10922)
var MOST = 220000                  // grains at most: a larger cover has larger grains
var FRAME = 1 / 60                 // s between two pictures while something happens, and while it only drifts:
var DRIFT = 1 / 30
var TURN = 2.1                     // s: one cover turns into the next
var CALLED = 5                     // s it stays after the pointer called it or left it

function clamp(v, a, b) { return v < a ? a : v > b ? b : v }
function pick(v, list) { return list.indexOf(v) >= 0 ? v : list[0] }
function num(v, a, b, d) { return typeof v === "number" && isFinite(v) ? clamp(v, a, b) : d }
// the settings (hud.albumInk) as they are used, whatever the file says
function tidy(c) {
    c = c || {}
    return { enabled: c.enabled === true, stay: pick(c.stay, STAYS), secs: num(c.secs, 4, 60, 10), swap: pick(c.swap, SWAPS),
             from: WAYS.indexOf(c.from) >= 0 ? c.from : "player", shape: pick(c.shape, SHAPES), size: num(c.size, 0.15, 0.75, 0.46), grain: num(c.grain, 1, 4, 1.6),
             loose: num(c.loose, 0, 1, 0.35), power: num(c.power, 0.2, 1, 1), beat: c.beat !== false, themed: c.themed === true, named: c.named === true,
             rest: c.rest === true, alone: c.alone === true, x: num(c.x, 0, 1, 0.3), y: num(c.y, 0, 1, 0.45) }
}
// how large it is on a w x h screen, px
function side(size, w, h) { return Math.min(h * size, w * 0.82) }
// the grains of a cover of s px: `per` in a row and as many rows, each `grain` px. part: 0.5 with light ink
function grains(s, grain, part) {
    var g = grain * clamp(s / 420, 0.62, 1.15), n = Math.min(MOST, s * s / (g * g) * 2.3) * (part || 1), per = Math.max(8, Math.round(Math.sqrt(n)))
    return { per: per, grain: s / per * Math.sqrt(2.3) }
}
function meshes(per) { var out = []; for (var i = 0; i < per * per; i += MESH) out.push({ first: i, count: Math.min(MESH, per * per - i) }); return out }
// where its middle may be, so that most of it stays on the screen: x and y as parts of the screen
function within(x, y, s, w, h) { var a = Math.min(0.5, s * 0.35 / w), b = Math.min(0.5, s * 0.35 / h); return { x: clamp(x, a, 1 - a), y: clamp(y, b, 1 - b) } }

// face: which of its two pictures is shown; have: what each holds. torn, want, gone, form and field are Cybergirl.js: touch, heal
function make(cells) {
    var f = []
    for (var i = 0; i < cells * 3; i++) f.push(0)
    return { form: 0, morph: 0, face: 0, have: ["", ""], awake: 0, wear: 0, time: Math.random() * 20, spin: 0, beat: 0, ring: 9, low: 0,
             gone: 0, want: 0, torn: 0, field: f, up: false }
}
function call(s, secs) { s.awake = Math.max(s.awake, secs || CALLED) }
// o: { cover: the song's picture or "", playing, age: s since the song began, progress: 0..1 } and the settings
function wanted(s, o) {
    if (!o.cover || (o.rest && !o.playing)) return false
    return o.stay === "song" || o.stay === "wear" || s.awake > 0 || (o.stay === "while" && o.age < o.secs)
}
// a picture is on the face that is not shown, waiting for its turn
function waiting(s, o) { return o.cover !== "" && s.have[s.face] !== o.cover && s.have[1 - s.face] === o.cover }
function flip(s) { s.face = 1 - s.face; s.morph = 0 }

// one step of dt seconds. Returns 2 while something happens, 1 while it only drifts, 0 when nothing moves or is drawn
function step(s, dt, o) {
    var worn = o.stay === "wear" ? clamp(o.progress, 0, 1) : 0, up = wanted(s, o), next = waiting(s, o)
    if (o.still) {
        if (next || s.morph > 0) flip(s)
        s.form = up && s.have[s.face] === o.cover ? 1 : 0
        s.wear = worn; s.gone = s.want = s.torn = s.beat = 0; s.ring = 9; s.up = up
        s.awake = Math.max(0, s.awake - dt)
        return 0
    }
    s.time += dt
    if (s.time > 7200) s.time -= 7200                  // the shaders count in 32 bits
    s.awake = Math.max(0, s.awake - dt)
    if (o.shape === "record" && o.playing) s.spin = (s.spin + dt * 0.35) % 6.2831853
    if (next && s.morph === 0) {
        if (s.form < 0.02 || (o.stay === "wear" && s.wear > 0.9)) flip(s)      // nothing of the last one is left to turn
        else if (o.swap === "turn" && up) s.morph = 1e-6
        else up = false
    }
    if (s.morph > 0) { s.morph += dt / TURN; if (s.morph >= 1) flip(s) }
    if (up && s.have[s.face] !== o.cover && s.form < 0.02) up = false          // its picture is still being read
    s.up = up
    s.form = clamp(s.form + dt * (up ? 0.42 : -0.42), 0, 1)
    s.wear += (worn - s.wear) * (1 - Math.exp(-dt * (worn < s.wear ? 1.6 : 4)))
    if (Math.abs(worn - s.wear) < 0.0005) s.wear = worn
    s.want *= Math.exp(-dt / 1.6)
    s.gone = clamp(s.gone + (s.want * 1.1 - s.gone) * (1 - Math.exp(-dt * 3)), 0, 1)
    if (s.gone < 0.0005 && s.want < 0.0005) s.gone = s.want = 0
    hear(s, dt, o.beat && o.playing ? o.level || 0 : 0)
    if (s.form <= 0) return up || s.torn > 0 ? 2 : 0
    return s.form < 1 || !up || s.morph > 0 || s.torn > 0 || s.gone > 0 || s.beat > 0.02 || s.ring < 1.6 ? 2 : 1
}
// the low end of the music: a beat is a jump over its own recent level; it swells the cover and sends a ring through the grains
function hear(s, dt, level) {
    if (level > s.low * 1.18 + 0.05 && s.ring > 0.45) { s.beat = clamp(0.45 + level * 0.7, 0, 1); s.ring = 0 }
    s.low += (level - s.low) * (1 - Math.exp(-dt * (level > s.low ? 9 : 4)))
    s.beat *= Math.exp(-dt * 6)
    if (s.beat < 0.01) s.beat = 0
    s.ring = Math.min(9, s.ring + dt * 2.6)
}
