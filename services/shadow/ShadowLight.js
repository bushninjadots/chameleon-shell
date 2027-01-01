.pragma library

// ShadowLight — where the light of the shadows stands, and what that does to one of them (services/ShadowLight.qml keeps the
// moving parts). Positions are px in the global layout of the displays. Pure, checked by tools/shadow-check.mjs.
var LIGHTS = ["above", "mouse", "day"]
var MOODS = {
    still: { light: "above", part: false, rise: false, music: false },
    gentle: { light: "mouse", part: false, rise: true, music: false },
    alive: { light: "mouse", part: true, rise: true, music: false }
}
function light(v) { return LIGHTS.indexOf(v) >= 0 ? v : "mouse" }
// "still", "gentle", "alive", or "" for a mix of one's own. The music is an extra on top of alive: it redraws the display all song long
function mood(cfg) {
    var c = cfg || {}
    for (var m in MOODS) if (MOODS[m].light === light(c.light) && MOODS[m].part === (c.part !== false) && MOODS[m].rise === (c.rise !== false) && (m === "alive" || MOODS[m].music === (c.music === true))) return m
    return ""
}

// The sun of an hour (0..24): it rises at six on the left and sets at six on the right. Low, the shadows are long; at noon short.
// -> { x, y, far, night }: where a widget's shadow falls, and how far off (0..1) the light is
function sun(hour) {
    var h = ((Number(hour) % 24) + 24) % 24
    if (!(h > 6 && h < 18)) return { x: 0, y: 14, far: 0.6, night: true }
    var a = (h - 6) / 12 * Math.PI, low = Math.max(0.3, Math.sin(a))
    var x = Math.cos(a) * 30 / low, y = 8 + 15 / low
    return { x: x, y: y, far: Math.min(1, Math.sqrt(x * x + y * y) / 120), night: false }
}
// The same for a light at lx, ly and a widget whose middle is at cx, cy: away from the light, further the further it is
function away(lx, ly, cx, cy) {
    var dx = cx - lx, dy = cy - ly, d = Math.sqrt(dx * dx + dy * dy) + 1, far = Math.min(1, d / 1000)
    var n = (8 + 62 * far) * Math.min(1, d / 90)
    return { x: dx / d * n, y: dy / d * n, far: far, night: false }
}

// s: ShadowLook.resolve(). fall: sun() or away(), or null when the light is above. drop: the length dial. lift, beat: 0..1
function live(s, fall, drop, lift, beat) {
    if (!s || !fall && !lift && !beat) return s
    var o = {}, up = 1 + 0.9 * lift
    for (var k in s) o[k] = s[k]
    if (fall) {
        var part = s.kind === "soft" ? 1 : s.kind === "halo" ? 0.25 : 0.4
        o.x = fall.x * drop * part + (s.side || 0); o.y = fall.y * drop * part
        if (s.kind === "soft") { o.range = s.range * (0.62 + 0.5 * fall.far); o.alpha = s.alpha * (1.12 - 0.3 * fall.far) * (fall.night ? 0.7 : 1) }
    }
    o.x *= up; o.y = o.y * up + 6 * lift
    if (!s.sharp) o.range *= 1 + 0.45 * lift + 0.3 * beat
    o.alpha = Math.min(1, o.alpha * (1 - 0.1 * lift) * (1 + 0.3 * beat))
    return o
}
// the shadow of app windows at a time of day; Hyprland takes whole px
function forWindows(s, sun, drop) {
    if (!s || !sun || s.kind !== "soft") return s
    var o = {}
    for (var k in s) o[k] = s[k]
    o.x = Math.round(sun.x * drop) + (s.side || 0); o.y = Math.round((sun.y + 6) * drop); o.alpha = s.alpha * (sun.night ? 0.75 : 1)
    return o
}
// l: ShadowLook.letters(). Letters are small: their shadow stays close, or nothing could be read
function liveLetters(l, fall, drop, lift, beat) {
    if (!l || !fall && !lift && !beat) return l
    var o = {}
    for (var k in l) o[k] = l[k]
    if (fall) { o.x = fall.x * drop * 0.22 + (l.side || 0); o.y = fall.y * drop * 0.22 + 2 }
    o.x *= 1 + lift; o.y = o.y * (1 + lift) + 4 * lift
    o.strength = Math.min(1, l.strength * (1 + 0.3 * beat))
    return o
}

// ── shadows that part ── eight soft holes along the way the pointer came, the newest first: [x, y, how open 0..1]
var HOLES = 8, STEP = 40
function part(holes, x, y, dt) {
    var out = holes.map(function (h) { return [h[0], h[1], h[2] * Math.exp(-dt * 1.15)] })
    if (!out.length) return [[x, y, 0.8]]
    var next = out[1], was = holes[0]
    if (next ? Math.abs(x - next[0]) + Math.abs(y - next[1]) > STEP : x !== was[0] || y !== was[1]) out.splice(1, 0, [x, y, 0.8])
    out[0] = [x, y, 0.8]
    return out.filter(function (h) { return h[2] > 0.02 }).slice(0, HOLES)
}
// the ones left behind have closed: nothing moves any more
function closed(holes) { return holes.length < 2 }
// sixteen numbers for a matrix4x4, whose columns are four of them
function packed(holes, from) {
    var m = []
    for (var row = 0; row < 4; row++) for (var i = from; i < from + 4; i++) m.push(row < 3 && holes[i] ? holes[i][row] : 0)
    return m
}

// music: how much louder it is now than it was just before. -> { slow, beat }
function pulse(was, level, dt) {
    var slow = was.slow + (level - was.slow) * (1 - Math.exp(-dt * 2.2))
    var hit = Math.max(0, Math.min(1, (level - slow) * 4))
    return { slow: slow, beat: Math.max(hit, was.beat * Math.exp(-dt * 5)) }
}
