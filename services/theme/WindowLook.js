.pragma library
.import "Contrast.js" as Contrast
.import "Oklch.js" as OK

// WindowLook — the shell's twelve shown colours (Theme._target, in its order) made from what tools/window-look.py read off a
// window, so the frame, the bar and the widgets look like a part of it. Checked by tools/window-match-check.mjs.

function _hex(h) { return { r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255, a: 1 } }
function _mix(a, b, k) { return { r: a.r + (b.r - a.r) * k, g: a.g + (b.g - a.g) * k, b: a.b + (b.b - a.b) * k, a: 1 } }

// what the reader printed, or null when it is not that
function parse(text) {
    var o
    try { o = JSON.parse(text) } catch (e) { return null }
    var ok = o && ["paper", "ink", "accent"].every(function (k) { return /^#[0-9a-f]{6}$/i.test(o[k]) })
    return ok ? { paper: o.paper, ink: o.ink, accent: o.accent, light: o.light === true, busy: o.busy === true } : null
}

// status: { nominal, warning }, the desk's own; they keep their meaning and stay readable here
function palette(read, status) {
    var base = _hex(read.paper), raw = _hex(read.ink)
    var ground = [base, _mix(base, raw, 0.05), _mix(base, raw, 0.1)]
    var floor = function (c) { var f = Contrast.floorColor(c, ground, 4.5); return { r: f.r, g: f.g, b: f.b, a: 1 } }
    var ink = floor(raw), accent = floor(_hex(read.accent))
    var sem = OK.semantics({ signal: accent, nominal: status.nominal, warning: status.warning })
    return {
        light: read.light, busy: read.busy, alpha: Contrast.floorAlpha(ink, 0.65, ground, 4.5),
        colours: ground.concat([Object.assign({}, ink, { a: 0.22 }), ink, floor(_mix(ink, base, 0.35)), accent,
            floor(sem.nominal), floor(sem.warning), accent, floor(_mix(accent, ink, 0.4)), floor(_mix(ink, accent, 0.35))])
    }
}
