.pragma library
// PetPhysics — pure motion for the desk pet (spec: docs/superpowers/specs/2026-11-30-desk-pet-design.md).
// Positions are the body centre in zone pixels; dt in seconds. Semi-implicit Euler, no allocation beyond the
// returned state object. Checked by tools/pet-check.mjs.

var SPRING_K = 120, HELD_K = 600, FRICTION = 2.5, RESTITUTION = 0.4
var SQUASH_K = 300, SQUASH_DAMP = 14, SQUASH_GAIN = 1 / 600
var STRETCH_MAX = 0.6, STRETCH_SPEED = 900
var EYE_RATE_L = 14, EYE_RATE_R = 9, EYE_DRIFT = 0.6
var GRAVITY = 1400, GROUND_FRICTION = 6, AIR_FRICTION = 0.6, LAND_BOUNCE = 0.25, LAND_STOP = 120, LAND_SQUASH_MAX = 0.9

function create(x, y) { return { x: x, y: y, vx: 0, vy: 0, svx: 0, svy: 0, squash: 0, squashV: 0, grounded: false } }
var SUB_DT = 1 / 120, LOOK_RATE = 12   // physics substep (stable at any frame rate); smoothing of the velocity the look uses

// v2 floor: the body centre rests on this line
function groundY(b) { return b.h - b.r }

// launch an arc that lands on targetX: vertical speed from the hop height, horizontal speed corrected for air friction
function hop(s, targetX, height, g) {
    var vy = -Math.sqrt(2 * g * Math.max(1, height)), t = 2 * Math.abs(vy) / g
    var k = AIR_FRICTION, vx = (targetX - s.x) * k / (1 - Math.exp(-k * t))
    return { x: s.x, y: s.y, vx: vx, vy: vy, svx: s.svx, svy: s.svy, squash: s.squash, squashV: s.squashV, grounded: false }
}

// substepped so a slow frame (dt up to 50 ms) never overshoots the stiff held spring (k·dt² and c·dt stay small);
// svx/svy: velocity low-passed for the stretch, so pointer-event jitter never flickers his shape
function step(s, dt, input) {
    var k = Math.max(1, Math.ceil(dt / SUB_DT)), h = dt / k, n = s
    for (var i = 0; i < k; i++) n = _step(n, h, input)
    var a = 1 - Math.exp(-LOOK_RATE * dt)
    var sx = s.svx === undefined ? n.vx : s.svx, sy = s.svy === undefined ? n.vy : s.svy
    n.svx = sx + (n.vx - sx) * a
    n.svy = sy + (n.vy - sy) * a
    return n
}

function _step(s, dt, input) {
    var n = { x: s.x, y: s.y, vx: s.vx, vy: s.vy, svx: s.svx, svy: s.svy, squash: s.squash, squashV: s.squashV, grounded: false }
    var mode = input.mode, t = input.target, b = input.bounds
    var gravity = mode === "ground" || mode === "air"
    if (gravity) {
        var onGround = !!s.grounded
        if (mode === "ground" && t) {
            var kg = SPRING_K, cg = 2 * Math.sqrt(kg)
            n.vx += (kg * (t.x - n.x) - cg * n.vx) * dt
        } else {
            n.vx *= Math.max(0, 1 - (onGround ? GROUND_FRICTION : AIR_FRICTION) * dt)
        }
        n.vy += GRAVITY * dt
    } else if ((mode === "spring" || mode === "held") && t) {
        var k = mode === "held" ? HELD_K : SPRING_K, c = 2 * Math.sqrt(k)
        n.vx += (k * (t.x - n.x) - c * n.vx) * dt
        n.vy += (k * (t.y - n.y) - c * n.vy) * dt
    } else {
        var f = Math.max(0, 1 - FRICTION * dt)
        n.vx *= f; n.vy *= f
    }
    n.x += n.vx * dt; n.y += n.vy * dt
    // zone edges: clamp, bounce the normal velocity, and turn the impact into squash
    if (b) {
        var lo = b.r, hiX = b.w - b.r, hiY = b.h - b.r
        var held = mode === "held"
        if (n.x < lo || n.x > hiX) {
            n.x = n.x < lo ? lo : hiX
            // held against an edge: he rests there (no bounce, no squash every frame while the pointer pulls on)
            if (held) n.vx = 0
            else { n.squashV += Math.abs(n.vx) * SQUASH_GAIN; n.vx = -n.vx * RESTITUTION }
        }
        if (gravity && n.y >= hiY) {
            // landing: squash with the impact, a small bounce for hard landings, otherwise stand
            n.y = hiY
            if (n.vy > 0) {
                if (!s.grounded) n.squashV += Math.min(LAND_SQUASH_MAX, n.vy * SQUASH_GAIN)   // real landings only, not standing
                n.vy = n.vy > LAND_STOP ? -n.vy * LAND_BOUNCE : 0
            }
            n.grounded = n.vy === 0
        } else if (n.y < lo || n.y > hiY) {
            n.y = n.y < lo ? lo : hiY
            if (held) n.vy = 0
            else { n.squashV += Math.abs(n.vy) * SQUASH_GAIN; n.vy = -n.vy * RESTITUTION }
        }
    }
    // the wobble: squash springs back to round
    n.squashV += (-SQUASH_K * n.squash - SQUASH_DAMP * n.squashV) * dt
    n.squash += n.squashV * dt
    return n
}

// stretch along the velocity, area-preserving (sx * sy = 1); impact squash flattens along the same axis
function deform(s) {
    var speed = Math.hypot(s.vx, s.vy)
    var st = 1 + Math.min(STRETCH_MAX, speed / STRETCH_SPEED)
    var q = 1 + Math.max(-0.5, Math.min(0.5, s.squash))
    var sx = st / q, sy = q / st
    return { sx: sx, sy: sy, angle: speed > 0 ? Math.atan2(s.vy, s.vx) * 180 / Math.PI : 0 }
}

function _ease(from, to, rate, dt) {
    var d = Math.atan2(Math.sin(to - from), Math.cos(to - from))   // shortest way round
    return from + d * (1 - Math.exp(-rate * dt))
}

// each eye turns on its own: with a pointer both ease toward it at different rates; without one the left eye
// returns forward and the right one wanders (the chameleon look). Radians.
// scan: [left, right] angles each eye eases to on its own (PetQuirks: independent eyes); null = the usual rule
function eyes(prev, eyePos, pointer, dt, scan) {
    if (scan) return [_ease(prev[0], scan[0], EYE_RATE_L, dt), _ease(prev[1], scan[1], EYE_RATE_R, dt)]
    if (pointer) {
        var a = Math.atan2(pointer.y - eyePos.y, pointer.x - eyePos.x)
        return [_ease(prev[0], a, EYE_RATE_L, dt), _ease(prev[1], a, EYE_RATE_R, dt)]
    }
    return [_ease(prev[0], 0, EYE_RATE_L, dt), prev[1] + EYE_DRIFT * dt]
}

function atRest(s, opts) {
    if (opts && opts.onFloor && !s.grounded) return false
    return Math.hypot(s.vx, s.vy) < 5 && Math.abs(s.squash) < 0.01 && Math.abs(s.squashV) < 0.05
}
