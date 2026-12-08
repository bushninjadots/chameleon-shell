.pragma library
// InkMath — pure maths for Inkform Music (design/inkform-music/HANDOVER.md §4), shared by MusicStage, MusicDisc and
// InkField and tested by tools/music-check.mjs. Spectrum in: AudioService.spectrum, 32 bins 0..1. Angles in radians.

var RING = 180
var CAP = 600                 // shell-scale particle cap (prototype: 1600)

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function avg(spec, a, b) {
    if (!spec || !spec.length) return 0
    var s = 0, n = 0
    for (var i = a; i <= b && i < spec.length; i++) { s += Number(spec[i]) || 0; n++ }
    return n ? s / n : 0
}
// bass / mid / high from 32 bins (prototype bins 1-7 / 8-59 / 60-199 of 512)
function bands(spec) { return { bass: avg(spec, 0, 2), mid: avg(spec, 3, 11), high: avg(spec, 12, 31) } }
// one smoothing step x += (raw - x) * k, or a decay when paused
function follow(x, raw, k) { return x + (raw - x) * k }

// no BPM from real players: a constant 0.45 rad/s, nudged by the kick
function targetOmega(playing, bass, reduce) { return (reduce || !playing) ? 0 : 0.45 * (1 + 0.5 * bass) }
function stepOmega(omega, target, playing, dt) { return omega + (target - omega) * Math.min(1, dt * (playing ? 1.6 : 1.1)) }

// mirrored ring level for point i of n: bins run low → high → low around the circle so the ring is symmetric
function ringLevel(spec, i, n) {
    if (!spec || !spec.length) return 0
    var t = i / n, b = Math.floor(Math.abs(t * 2 - 1) * 23)
    return clamp(Number(spec[b]) || 0, 0, 1)
}
function ringRadius(level, r0, bass) { return r0 + level * 26 * (0.6 + bass) }
function energy(bass, boost) { return Math.min(1.4, bass * 1.2 + boost) }
function spawnCount(e, omega) { return Math.floor(3 + 20 * e + 4 * Math.abs(omega)) }

// particles: { a, r, va, vr, life, dec } in polar form around the disc centre
function spawn(list, n, ang, omega, r0, spec, bass, e, rnd) {
    var rand = rnd || Math.random
    for (var k = 0; k < n && list.length < CAP; k++) {
        var j = Math.floor(rand() * RING), th = j / RING * Math.PI * 2 + ang
        list.push({ a: th, r: ringRadius(ringLevel(spec, j, RING), r0, bass) + rand() * 4,
                    va: omega * (0.9 + rand() * 0.2), vr: (0.15 + rand() * (0.6 + e * 2.2)) * 60,
                    life: 1, dec: 0.25 + rand() * 0.7 })
    }
    return list
}
// one step; returns segments [x0, y0, x1, y1, bucket] (bucket 0..3 by remaining life) and drops dead particles.
// mouse: { x, y } in the same space as cx/cy, or null
function step(list, dt, omega, r0, cx, cy, mouse) {
    var segs = []
    for (var i = list.length - 1; i >= 0; i--) {
        var p = list[i]
        var fall = Math.pow(r0 / Math.max(r0, p.r), 1.6)
        p.va += (omega * fall - p.va) * Math.min(1, dt * 3)
        p.vr *= Math.pow(0.25, dt)
        var x0 = cx + Math.cos(p.a) * p.r, y0 = cy + Math.sin(p.a) * p.r
        if (mouse) {
            var mx = x0 - mouse.x, my = y0 - mouse.y, md = mx * mx + my * my
            if (md < 10000) {
                var l = Math.sqrt(md) || 1, f = (1 - l / 100) * 400 * dt, ux = Math.cos(p.a), uy = Math.sin(p.a)
                p.vr += (mx * ux + my * uy) / l * f * 60
                p.va += (-mx * uy + my * ux) / l * f / p.r * 2
            }
        }
        p.a += p.va * dt
        p.r = Math.max(r0 - 2, p.r + p.vr * dt)
        p.life -= p.dec * dt
        if (p.life <= 0) { list.splice(i, 1); continue }
        segs.push([x0, y0, cx + Math.cos(p.a) * p.r, cy + Math.sin(p.a) * p.r, Math.min(3, Math.floor(p.life * 4))])
    }
    return segs
}

function fmt(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0)), m = Math.floor(s / 60)
    return m + ":" + (s % 60 < 10 ? "0" : "") + (s % 60)
}
function fmtLong(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0)), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
    return h ? h + " h " + m + " min" : m + " min"
}
// drag around the centre: signed angle change between two pointer positions, unwrapped to -pi..pi
function angleDelta(cx, cy, x0, y0, x1, y1) {
    var d = Math.atan2(y1 - cy, x1 - cx) - Math.atan2(y0 - cy, x0 - cx)
    while (d > Math.PI) d -= Math.PI * 2
    while (d < -Math.PI) d += Math.PI * 2
    return d
}
