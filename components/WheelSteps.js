.pragma library

// WheelSteps — turn wheel deltas into whole steps (chameleon-j8t). A mouse notch is 120 angle units, high-resolution
// wheels send fractions of that and touchpads send many small pixel deltas per swipe: before this every event was one
// step, so a two-finger swipe flew through workspaces / tracks / volume, and a horizontal-only scroll (y = 0) counted as
// "down". Pure; checked by tools/wheel-steps-check.mjs.
//
// feed(acc, angleY, pixelY, now, opts) -> { acc, steps }  steps > 0 = up / back, < 0 = down / forward
//   acc: { sum, unit, t, last } (start with {}); opts: { pxPerStep = 40, resetMs = 300, cooldownMs = 0 }
//   - pixelY (touchpad) wins over angleY when non-zero; a source switch, an idle gap > resetMs or a direction flip restarts
//   - cooldownMs > 0: at most one step per cooldown (discrete actions: skip track, toggle split); the remainder is dropped
function feed(acc, angleY, pixelY, now, opts) {
    var o = opts || {}
    var px = o.pxPerStep > 0 ? o.pxPerStep : 40
    var resetMs = o.resetMs > 0 ? o.resetMs : 300
    var a = acc || {}
    var usePx = !!pixelY
    var d = usePx ? Number(pixelY) : Number(angleY) || 0
    var out = { sum: a.sum || 0, unit: a.unit || "", t: a.t || 0, last: typeof a.last === "number" ? a.last : null }   // last: null = never stepped
    if (!d) return { acc: out, steps: 0 }                     // horizontal-only or empty event
    var unit = usePx ? "px" : "angle"
    if (out.unit !== unit || now - out.t > resetMs || (out.sum && (out.sum > 0) !== (d > 0))) out.sum = 0
    out.unit = unit; out.t = now
    out.sum += d
    var per = usePx ? px : 120
    var steps = out.sum > 0 ? Math.floor(out.sum / per) : -Math.floor(-out.sum / per)
    if (!steps) return { acc: out, steps: 0 }
    out.sum -= steps * per
    if (o.cooldownMs > 0) {
        if (out.last !== null && now - out.last < o.cooldownMs) return { acc: out, steps: 0 }
        steps = steps > 0 ? 1 : -1
        out.sum = 0
        out.last = now
    }
    return { acc: out, steps: steps }
}

// accel(state, steps, now, opts) -> { state, steps } — gentle speed-up for a fast spin through a long list (filmstrip):
//   a step within fastMs of the previous one extends the streak; every `every` streak steps add one card, up to 1 + maxExtra.
//   A pause or a direction flip drops back to one card per step. state: { t, streak, dir } (start with {}).
function accel(state, steps, now, opts) {
    var o = opts || {}
    var fastMs = o.fastMs > 0 ? o.fastMs : 60
    var every = o.every > 0 ? o.every : 4
    var maxExtra = o.maxExtra >= 0 ? o.maxExtra : 2
    var s = state || {}
    var out = { t: s.t || 0, streak: s.streak || 0, dir: s.dir || 0 }
    if (!steps) return { state: out, steps: 0 }
    var dir = steps > 0 ? 1 : -1
    out.streak = (dir === out.dir && now - out.t <= fastMs) ? out.streak + Math.abs(steps) : Math.abs(steps) - 1
    out.t = now; out.dir = dir
    var mult = 1 + Math.min(maxExtra, Math.floor(out.streak / every))
    return { state: out, steps: steps * mult }
}
