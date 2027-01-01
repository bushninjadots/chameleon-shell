.pragma library

// FrameMusicMath — sound to frame movement, without any state: spectrum bins in, twelve bands (0..1) round the frame out.
// FrameMusicSwell keeps the state between frames; tools/frame-music-check.mjs tests this file.

var BANDS = 12

// the settings' names in the order the shader numbers them
var MATERIALS = ["silk", "aurora", "contour", "liquid"]
var SHAPES = ["flow", "ribbon", "cells", "filament"]
var EFFECTS = ["clean", "shimmer", "echo", "prism", "bloom", "caustic", "afterglow"]
var COLOR_MODES = ["flow", "spectrum", "pulse", "static"]

function indexOf(list, value, fallback) {
    var at = list.indexOf(value)
    return at < 0 ? fallback || 0 : at
}

function unit(v) { return Math.max(0, Math.min(1, Number(v) || 0)) }

// EQ profiles: gain at five evenly spaced points from the lowest to the highest bin, straight lines between
var PROFILES = {
    bass: [1.9, 1.4, 0.9, 0.65, 0.5],
    warm: [1.45, 1.3, 1, 0.8, 0.65],
    vocal: [0.55, 1.05, 1.65, 1.1, 0.55],
    treble: [0.5, 0.65, 0.9, 1.4, 1.9],
    smile: [1.6, 1, 0.6, 1, 1.6]
}

function profileGain(name, at) {
    var curve = PROFILES[name]
    if (!curve) return 1
    var x = unit(at) * (curve.length - 1), i = Math.min(curve.length - 2, Math.floor(x))
    return curve[i] + (curve[i + 1] - curve[i]) * (x - i)
}

// strength 0 = untouched, 1 = the whole curve
function applyProfile(levels, name, strength) {
    var list = levels || [], amount = unit(strength)
    if (!PROFILES[name] || amount === 0) return list
    return list.map(function (v, i) { return unit(unit(v) * Math.pow(profileGain(name, list.length > 1 ? i / (list.length - 1) : 0.5), amount)) })
}

// each pass blends a bin with its neighbours (1-2-1), so more passes give a softer outline
function smoothLevels(levels, passes) {
    var list = levels || [], n = Math.max(0, Math.min(8, Math.round(passes || 0))), last = list.length - 1
    if (n < 1 || last < 2) return list
    list = list.slice()
    for (; n > 0; n--) {
        var before = list[0]
        for (var i = 0; i <= last; i++) {
            var v = list[i]
            list[i] = (before + 2 * v + (i < last ? list[i + 1] : v)) / 4
            before = v
        }
    }
    return list
}

// Any number of bins to twelve bands: the power in each slice of the spectrum, on a loudness curve that rises fast and
// then flattens, so quiet music still moves the frame and loud music does not pin it.
function bands(levels) {
    var bins = levels || [], out = []
    for (var b = 0; b < BANDS; b++) {
        var first = Math.floor(b * bins.length / BANDS), end = Math.max(first + 1, Math.floor((b + 1) * bins.length / BANDS)), power = 0
        for (var i = first; i < end; i++) { var v = unit(bins[i]); power += v * v }
        var rms = Math.sqrt(power / (end - first))
        out.push((1 - Math.exp(-2.4 * rms)) / (1 - Math.exp(-2.4)))
    }
    return out
}

// Pushes the bands away from their average, so the outline keeps its shape when everything is equally loud.
function relief(list, amount) {
    var mean = loudness(list)
    return list.map(function (v) { return unit(v + (v - mean) * amount) })
}

function loudness(list) {
    var sum = 0
    for (var i = 0; i < list.length; i++) sum += list[i]
    return list.length ? sum / list.length : 0
}

// What the frame hears in a spectrum: the twelve bands and their loudness. It holds until the next spectrum or another
// setting, so FrameMusicSwell asks once for each and not on every picture.
function hear(levels, sensitivity, compression, profile, accent, smoothing) {
    var bins = [], list = levels || []
    for (var i = 0; i < list.length; i++) bins.push(drive(list[i], sensitivity, compression))
    var heard = bands(smoothLevels(applyProfile(bins, profile, accent), smoothing))
    return { bands: heard, loud: loudness(heard) }
}

// Moves a value toward a target. riseTime / fallTime: seconds to cover 63 % of the way, whatever the frame rate.
function ease(value, target, dt, riseTime, fallTime) {
    return target + (value - target) * keep(dt, target > value ? riseTime : fallTime)
}
// the share of the way that is still left after dt
function keep(dt, time) { return Math.exp(-dt / Math.max(0.001, time)) }

// the same for a list, and exactly onto the target once the rest cannot be seen (`least`). riseTime 0: up at once
function follow(list, targets, dt, riseTime, fallTime, least) {
    var up = riseTime > 0 ? keep(dt, riseTime) : 0, down = keep(dt, fallTime), out = []
    for (var i = 0; i < targets.length; i++) {
        var to = targets[i], next = to + (list[i] - to) * (to > list[i] ? up : down)
        out.push(Math.abs(next - to) < least ? to : next)
    }
    return out
}

// The frame's bays (Geometry.cutoutBays) as the shader reads them, count per edge: [centre, half width at the floor, depth,
// slope run per px of depth, negative for S-curved shoulders], along the edge from the opening's corner. More bays than slots: the last ones merge into one.
var WALL = 400
function bayUniforms(list, count) {
    var bays = (list || []).filter(function (b) { return b && b.depth > 0 }), out = []
    if (bays.length > count) {
        var rest = bays.slice(count - 1), last = Object.assign({}, rest[0])
        rest.forEach(function (b) { last.x0 = Math.min(last.x0, b.x0); last.x1 = Math.max(last.x1, b.x1); last.depth = Math.max(last.depth, b.depth) })
        bays = bays.slice(0, count - 1).concat([last])
    }
    for (var i = 0; i < count; i++) {
        var b = bays[i]
        // a wing against the side of the screen runs on into it (Geometry.cutoutBase): its outer shoulder lies far outside
        if (b && b.wall === "left") b = Object.assign({}, b, { x0: -WALL })
        if (b && b.wall === "right") b = Object.assign({}, b, { x1: b.x1 + WALL })
        out.push(b ? [(b.x0 + b.x1) / 2, Math.max(0, (b.x1 - b.x0) / 2 - (b.slope || 0)), b.depth, (b.curve === "concave" && b.slope >= 2 ? -1 : 1) * (b.slope || 0) / b.depth] : [0, 0, 0, 0])
    }
    return out
}

// the widgets that hang from the frame: [centre, half width, depth, edge 0..3 clockwise from the top], along each edge
function panelUniforms(list, count) {
    var out = (list || []).slice(0, count).map(function (b) { return [(b.x0 + b.x1) / 2, (b.x1 - b.x0) / 2, b.depth, b.side] })
    while (out.length < count) out.push([0, 0, 0, 0])
    return out
}

// The rounding of an edge's bay shoulders: Geometry.filleted gives a corner at most half of the line beside it.
function filletOf(list) {
    return (list || []).reduce(function (r, b) { return Math.max(r, Math.min(b.radius || 0, Math.sqrt(b.depth * b.depth + (b.slope || 0) * (b.slope || 0)) / 2)) }, 0)
}

// Input curve: compression lifts quiet bins toward the loud ones (0 = the plain curve, 1 = nearly level).
function drive(v, sensitivity, compression) {
    var c = Math.max(0, Math.min(1, Number(compression) || 0))
    return Math.min(1, Math.pow(Math.max(0, Number(v) || 0), 0.72 * (1 - 0.6 * c)) * sensitivity)
}

// The preview beat, 32 bins at t seconds: a kick twice a second, an off-beat hat and a tune wandering between them.
function demoLevels(t) {
    var beat = (t * 2) % 1, kick = Math.exp(-7 * beat), hat = Math.exp(-14 * ((beat + 0.5) % 1))
    var tune = 0.45 + 0.22 * Math.sin(t * 0.9) + 0.08 * Math.sin(t * 2.3)
    var out = []
    for (var i = 0; i < 32; i++) {
        var x = i / 31, near = (x - tune) / 0.13
        out.push(unit(0.08 + 0.85 * kick * Math.exp(-9 * x) + 0.55 * Math.exp(-near * near) + 0.4 * hat * x * x))
    }
    return out
}
