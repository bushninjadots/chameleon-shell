.pragma library
// PetBrain — the desk pet's behaviour as a pure state machine (spec: docs/superpowers/specs/2026-11-30-desk-pet-design.md).
// States: sleep | wander | curious | held | flung. Every call returns a new object; DeskPet.qml feeds it events and
// asks wantsFrames() whether the frame loop may run. Checked by tools/pet-check.mjs.

var SLEEP_AFTER = 30000, WAKE_MIN = 20000, WAKE_SPAN = 40000, WATCH_MS = 2000, FLING_SPEED = 80

function _copy(b) {
    return { state: b.state, since: b.since, nextWakeAt: b.nextWakeAt, hops: b.hops, hopping: b.hopping,
             tongueAt: b.tongueAt, watchUntil: b.watchUntil, paused: b.paused, pointerIn: b.pointerIn, lastPointerAt: b.lastPointerAt,
             still: false }
}
function _to(n, state, now) { n.state = state; n.since = now; return n }
function _sleep(n, now, rand) { n.hopping = false; n.hops = 0; n.watchUntil = -1; n.nextWakeAt = now + WAKE_MIN + rand * WAKE_SPAN; return _to(n, "sleep", now) }
function _wander(n, now, rand) { n.hopping = false; n.hops = 1 + Math.floor(rand * 3); n.watchUntil = -1; return _to(n, "wander", now) }

function initial(now, rand) {
    return { state: "sleep", since: now, nextWakeAt: now + WAKE_MIN + rand * WAKE_SPAN, hops: 0, hopping: false,
             tongueAt: -1, watchUntil: -1, paused: false, pointerIn: false, lastPointerAt: now, still: false }
}

function next(b, ev, now, rand, opts) {
    var n = _copy(b), rm = !!(opts && opts.reducedMotion)
    switch (ev.type) {
    case "still":                                  // caught up with a parked pointer: stop frames until it moves
        n.still = n.state === "curious"
        return n
    case "moved":
        return n
    case "pointerEnter":
        n.pointerIn = true; n.lastPointerAt = now; n.watchUntil = -1
        if (n.state === "sleep" || n.state === "wander") {
            n.hopping = false
            n.tongueAt = rm ? -1 : now            // one flick per approach
            _to(n, "curious", now)
        }
        return n
    case "pointerLeave":
        n.pointerIn = false; n.lastPointerAt = now
        if (n.state === "curious") n.watchUntil = now + WATCH_MS
        return n
    case "press":
        n.hopping = false; n.watchUntil = -1
        return _to(n, "held", now)
    case "release":
        if (n.state !== "held") return n
        if ((ev.speed || 0) > FLING_SPEED && !rm) return _to(n, "flung", now)
        if (!n.pointerIn) n.watchUntil = now + WATCH_MS       // pointer already gone: watch, then wander
        return _to(n, "curious", now)
    case "settled":
        if (n.state !== "flung") return n
        return n.pointerIn ? _to(n, "curious", now) : _wander(n, now, rand)
    case "hopStart":
        if (n.state === "wander") n.hopping = true
        return n
    case "hopDone":
        if (n.state !== "wander") return n
        n.hopping = false; n.hops -= 1
        return n.hops <= 0 ? _sleep(n, now, rand) : n
    case "gate":
        n.paused = !!ev.blocked
        return n
    case "tick":
        if (n.paused) return n
        if (n.state === "sleep") return !rm && now >= n.nextWakeAt ? _wander(n, now, rand) : n
        if ((n.state === "curious" || n.state === "wander") && !n.pointerIn && !n.hopping && now - n.lastPointerAt >= SLEEP_AFTER)
            return _sleep(n, now, rand)
        if (n.state === "curious" && !n.pointerIn && n.watchUntil >= 0 && now >= n.watchUntil && !rm)
            return _wander(n, now, rand)
        return n
    }
    return n
}

function wantsFrames(b, opts) {
    if (b.paused || (opts && opts.reducedMotion)) return false
    return (b.state === "curious" && !b.still) || b.state === "held" || b.state === "flung" || (b.state === "wander" && b.hopping)
}
