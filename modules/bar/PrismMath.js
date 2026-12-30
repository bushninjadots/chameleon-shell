.pragma library
// PrismMath — pure roll physics and geometry for PrismStrip (chameleon-66b). Angles are degrees; face i sits at
// i * step around the prism, and "angle" is which way the prism currently points. Checked by tools/prism-check.mjs.

var FEELS = {
    snappy: { k: 380, c: 30, detent: 320, friction: 4 },
    dial:   { k: 520, c: 26, detent: 600, friction: 2.5 },
    heavy:  { k: 160, c: 24, detent: 180, friction: 6 },
    wobbly: { k: 220, c: 9,  detent: 260, friction: 1.5 }
}
// used while a bar has no prism.faces of its own; every key is an ordinary bar module (ModuleCatalog)
// ready-made faces for BAR › NOTCH & PILL › Prism (+ templates); every key is an ordinary bar module
var FACE_TEMPLATES = [
    { name: "NOW",    keys: ["clock"] },
    { name: "SYS",    keys: ["net", "volume", "battery"] },
    { name: "MEDIA",  keys: ["player"] },
    { name: "SPACE",  keys: ["overview", "layout"] },
    { name: "TOOLS",  keys: ["shot", "record", "tray"] },
    { name: "AGENTS", keys: ["herdr", "updates"] }
]
var DEFAULT_FACES = [
    { name: "NOW",   keys: ["clock", "weather", "bento"] },
    { name: "MEDIA", keys: ["player", "visualizer", "lofi"] },
    { name: "SYS",   keys: ["drives", "displays", "kblayout", "settings"] }
]

// wings (layout "wings"): the left and right sections as small prisms of their own (zero duplicates across all 3)
var WING_TEMPLATES = {
    left:  [ { name: "GO",     keys: ["launcher", "workspaces", "pinned", "title"] },
             { name: "VIEW",   keys: ["overview", "layout"] },
             { name: "WORK",   keys: ["notes", "tasks", "stash"] } ],
    right: [ { name: "STATUS", keys: ["net", "volume", "battery"] },
             { name: "ALERTS", keys: ["notifications", "updates", "herdr"] },
             { name: "TOOLS",  keys: ["shot", "record", "colorpick", "tray"] } ]
}
function _list(v) { var out = []; for (var i = 0; v && typeof v !== "string" && i < v.length; i++) out.push(v[i]); return out }
// { name, keys[] } faces from hand-edited state (QVariantList-safe), at most 6
function cleanFaces(src) {
    var out = [], s = _list(src)
    for (var i = 0; i < s.length && out.length < 6; i++) {
        var f = s[i]
        if (!f || typeof f !== "object") continue
        var ks = _list(f.keys).filter(function (k) { return typeof k === "string" })
        out.push({ name: String(f.name || "").slice(0, 10), keys: ks })
    }
    return out
}
function faceKeys(faces) { var out = []; for (var i = 0; i < faces.length; i++) out = out.concat(faces[i].keys); return out }
function centerFaces(pcfg) { var f = cleanFaces(pcfg && pcfg.faces); return f.length ? f : DEFAULT_FACES }
// a wing's faces: its own (prism.wings.<side>.faces) or the templates, minus modules the centre (and, for the right
// wing, the left wing) already shows; whatever sits in that bar section today joins the first face, so turning
// wings on hides nothing
function wingFaces(side, pcfg, sectionKeys, otherKeys) {
    var own = cleanFaces(pcfg && pcfg.wings && pcfg.wings[side] && pcfg.wings[side].faces)
    if (own.length) return own
    var used = faceKeys(centerFaces(pcfg)).concat(_list(otherKeys))
    var taken = function (k) { return used.indexOf(k) >= 0 }
    var faces = (WING_TEMPLATES[side] || []).map(function (t) { return { name: t.name, keys: t.keys.filter(function (k) { return !taken(k) }) } })
    var all = faceKeys(faces), extra = _list(sectionKeys).filter(function (k) { return typeof k === "string" && !taken(k) && all.indexOf(k) < 0 })
    if (faces.length) faces[0].keys = extra.concat(faces[0].keys)
    faces = faces.filter(function (f) { return f.keys.length > 0 })
    return faces.length ? faces : [{ name: side.toUpperCase(), keys: [] }]
}
// both wings at once: the right wing skips what the left one shows; elsewhere = modules placed outside the bar
// sections (the screen corners), which the wings' templates skip too
function wingsFor(pcfg, leftKeys, rightKeys, elsewhere) {
    var away = _list(elsewhere)
    var l = wingFaces("left", pcfg, leftKeys, away)
    return { left: l, right: wingFaces("right", pcfg, rightKeys, faceKeys(l).concat(away)) }
}
// every module key sitting in a screen corner (layout.corners)
function cornerKeys(corners) {
    var out = [], ids = ["tl", "tr", "bl", "br"]
    for (var i = 0; corners && i < ids.length; i++) out = out.concat(_list(corners[ids[i]]))
    return out
}

function feel(name) { return FEELS[name] || FEELS.snappy }
function mod(a, n) { return ((a % n) + n) % n }
function step(n) { return 360 / Math.max(1, n) }
function front(angle, n) { return n < 1 ? 0 : mod(Math.round(angle / step(n)), n) }
// signed angle (-180..180) of face i away from the front
function rel(i, angle, n) { return n <= 1 ? 0 : mod(i * step(n) - angle + 180, 360) - 180 }
function apothem(h, n) { return n < 3 ? 0 : h / (2 * Math.tan(Math.PI / n)) }

// the target angle that shows face idx, taking the shortest way (dir: +1 / -1 forces a direction, 0 = shortest)
function targetFor(idx, current, n, dir) {
    if (n < 1) return current
    var s = step(n), cur = Math.round(current / s), best = cur, bd = 1e9
    for (var k = cur - n; k <= cur + n; k++) {
        if (mod(k, n) !== mod(idx, n)) continue
        var d = k - cur
        if (dir && d !== 0 && (d > 0) !== (dir > 0)) continue
        if (Math.abs(d) < bd) { bd = Math.abs(d); best = k }
    }
    return best * s
}

// one physics step. s = { x, v, t, free }. Spring toward t; while free, coast on detents with friction and settle
// into the nearest face once slow. Returns true while still moving.
function advance(s, dt, f, n) {
    var sub = Math.max(1, Math.ceil(dt * 600)), h = dt / sub, st = step(n)
    for (var i = 0; i < sub; i++) {
        if (s.free) {
            var ph = s.x / st * 2 * Math.PI
            s.v += (-f.detent * Math.sin(ph) * st / (2 * Math.PI) - f.friction * s.v) * h
            s.x += s.v * h
            if (Math.abs(s.v) < 25) { s.free = false; s.t = Math.round(s.x / st) * st }
        } else {
            s.v += (-f.k * (s.x - s.t) - f.c * s.v) * h
            s.x += s.v * h
        }
    }
    // a tenth of a degree is a thirtieth of a pixel at the edge of a bar: what follows would be frames nobody sees
    if (!s.free && Math.abs(s.x - s.t) < 0.1 && Math.abs(s.v) < 2) { s.x = s.t; s.v = 0; return false }
    return true
}

// island width while rolling: smoothstep between the two faces around the angle
function widthAt(angle, widths) {
    var n = widths.length
    if (n === 0) return 0
    if (n === 1) return widths[0]
    var q = angle / step(n), i0 = Math.floor(q), f = q - i0, e = f * f * (3 - 2 * f)
    return widths[mod(i0, n)] + (widths[mod(i0 + 1, n)] - widths[mod(i0, n)]) * e
}
