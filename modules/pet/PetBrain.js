.pragma library
// PetBrain — the desk pet's behaviour as a pure state machine (specs: docs/superpowers/specs/2026-11-30-desk-pet-design.md,
// 2026-12-01-desk-pet-v2-design.md). States: sleep | wander | curious | petted | peek | perch | held | flung (perch: up under
// the prism island, drawn by pet/PetPerch.qml). Every call returns a
// new object; DeskPet.qml feeds it events and asks wantsFrames() whether the frame loop may run. opts: { reducedMotion,
// mood } (mood() of the hour). Checked by tools/pet-check.mjs.

var SLEEP_AFTER = 30000, WAKE_MIN = 20000, WAKE_SPAN = 40000, WATCH_MS = 2000, FLING_SPEED = 80
var PET_MS = 600, SNACK_EVERY = 20000, PEEK_EVERY = 20000, PEEK_CHANCE = 0.6, LONG_AGO = -1e12
var PERCH_EVERY = 240000, PERCH_CHANCE = 0.25   // climbing up to hang under the prism: at most every 4 min, 1 hop in 4
var CHESHIRE_EVERY = 35000, CHESHIRE_CHANCE = 0.35, CHESHIRE_MIN = 4200, CHESHIRE_SPAN = 2800

var MOODS = {
    night:   { name: "night",   wakeScale: 2.5, hopsMin: 1, hopsMax: 1, camoMix: 0.92, camoOpacity: 0.35 },
    morning: { name: "morning", wakeScale: 0.6, hopsMin: 2, hopsMax: 4, camoMix: 0.85, camoOpacity: 0.45 },
    day:     { name: "day",     wakeScale: 1,   hopsMin: 1, hopsMax: 3, camoMix: 0.85, camoOpacity: 0.45 }
}
function mood(hour) { return hour >= 22 || hour < 6 ? MOODS.night : hour < 11 ? MOODS.morning : MOODS.day }
function _mood(opts) { return (opts && opts.mood) || MOODS.day }

function _copy(b) {
    return { state: b.state, since: b.since, nextWakeAt: b.nextWakeAt, hops: b.hops, hopping: b.hopping,
             tongueAt: b.tongueAt, watchUntil: b.watchUntil, paused: b.paused, pointerIn: b.pointerIn, lastPointerAt: b.lastPointerAt,
             still: false, slowSince: b.slowSince, lastSnackAt: b.lastSnackAt, lastPeekAt: b.lastPeekAt, peek: b.peek,
             homeward: b.homeward, lastPerchAt: b.lastPerchAt, lastCheshireAt: b.lastCheshireAt, cheshireUntil: b.cheshireUntil, cheshireReturn: b.cheshireReturn }
}
function _to(n, state, now) { n.state = state; n.since = now; return n }
function _wakeIn(rand, m) { return (WAKE_MIN + rand * WAKE_SPAN) * m.wakeScale }
function _sleep(n, now, rand, m) {
    n.hopping = false; n.hops = 0; n.homeward = false; n.watchUntil = -1; n.slowSince = -1; n.nextWakeAt = now + _wakeIn(rand, m)
    return _to(n, "sleep", now)
}
function _wander(n, now, rand, m) {
    n.hopping = false; n.hops = m.hopsMin + Math.min(m.hopsMax - m.hopsMin, Math.floor(rand * (m.hopsMax - m.hopsMin + 1)))
    n.homeward = n.hops === 1; n.watchUntil = -1; n.slowSince = -1; n.peek = null
    return _to(n, "wander", now)
}

function initial(now, rand, m) {
    return { state: "sleep", since: now, nextWakeAt: now + _wakeIn(rand, m || MOODS.day), hops: 0, hopping: false,
             tongueAt: -1, watchUntil: -1, paused: false, pointerIn: false, lastPointerAt: now, still: false,
             slowSince: -1, lastSnackAt: LONG_AGO, lastPeekAt: LONG_AGO, peek: null, homeward: false, lastPerchAt: LONG_AGO,
             lastCheshireAt: LONG_AGO, cheshireUntil: -1, cheshireReturn: "wander" }
}

function next(b, ev, now, rand, opts) {
    var n = _copy(b), rm = !!(opts && opts.reducedMotion), m = _mood(opts)
    switch (ev.type) {
    case "still":                                  // caught up with a parked pointer: stop frames until it moves
        n.still = n.state === "curious"
        return n
    case "moved":
        return n
    case "pointerEnter":
        n.pointerIn = true; n.lastPointerAt = now; n.watchUntil = -1; n.slowSince = -1
        if (n.state === "cheshire") {
            n.tongueAt = rm ? -1 : now
            n.cheshireUntil = Math.max(n.cheshireUntil, now + 3500)
        } else if (n.state === "sleep" || n.state === "wander") {
            n.hopping = false
            n.tongueAt = rm ? -1 : now            // one flick per approach
            _to(n, "curious", now)
        }
        return n
    case "pointerLeave":
        n.pointerIn = false; n.lastPointerAt = now; n.slowSince = -1
        if (n.state === "petted") _to(n, "curious", now)
        if (n.state === "curious") n.watchUntil = now + WATCH_MS
        if (n.state === "cheshire") n.cheshireUntil = Math.min(n.cheshireUntil, now + 1800)
        return n
    case "slowOver":                               // pointer slow over the top half of his body
        n.lastPointerAt = now
        if (n.state !== "curious" && n.state !== "petted") return n
        if (n.slowSince < 0) { n.slowSince = now; return n }
        if (n.state === "curious" && now - n.slowSince >= PET_MS) _to(n, "petted", now)
        return n
    case "fastOrAway":
        n.slowSince = -1
        return n.state === "petted" ? _to(n, "curious", now) : n
    case "petDone":
        n.slowSince = -1
        return n.state === "petted" ? _to(n, "curious", now) : n
    case "snack":                                  // a toast or capture landed: one flick per 20 s, awake only
        if (rm || n.state === "sleep" || n.state === "held" || n.state === "peek" || n.state === "perch" || now - n.lastSnackAt < SNACK_EVERY) return n
        n.tongueAt = now; n.lastSnackAt = now
        return n
    case "peekStart":                              // the hop target is under a window: sometimes peek over it
        if (rm || n.paused || n.state !== "wander" || n.hopping || now - n.lastPeekAt < PEEK_EVERY || rand >= PEEK_CHANCE) return n
        n.lastPeekAt = now; n.peek = ev.covered || null
        return _to(n, "peek", now)
    case "perchStart":                             // instead of a hop: climb up and hang under the prism (ev.force: always)
        if (n.paused || n.hopping || !(n.state === "wander" || (ev.force && (n.state === "curious" || (ev.wake && n.state === "sleep"))))) return n
        if (!ev.force && (now - n.lastPerchAt < PERCH_EVERY || rand >= PERCH_CHANCE)) return n
        n.lastPerchAt = now; n.watchUntil = -1; n.slowSince = -1
        return _to(n, "perch", now)
    case "perchDone":                              // dropped back down to the floor: a couple of extra hops out before home
        if (n.state !== "perch") return n
        n = _wander(n, now, rand, m)
        n.hops += 2; n.homeward = false
        return n
    case "peekDone":
        if (n.state !== "peek") return n
        n.peek = null
        return _to(n, "wander", now)
    case "cheshireStart":
        if (rm || n.paused) return n
        if (ev.force) {
            if (n.state === "held" || n.state === "peek" || n.state === "perch" || n.state === "cheshire") return n
        } else {
            if ((n.state !== "sleep" && !(n.state === "wander" && !n.hopping)) || now - n.lastCheshireAt < CHESHIRE_EVERY || rand >= CHESHIRE_CHANCE) return n
        }
        n.cheshireReturn = n.state === "sleep" ? "sleep" : (n.pointerIn ? "curious" : "wander")
        n.lastCheshireAt = now
        n.cheshireUntil = now + CHESHIRE_MIN + Math.round(rand * CHESHIRE_SPAN)
        n.hopping = false; n.watchUntil = -1; n.slowSince = -1; n.peek = null
        return _to(n, "cheshire", now)
    case "cheshireDone":
        if (n.state !== "cheshire") return n
        n.cheshireUntil = -1
        if (n.pointerIn) return _to(n, "curious", now)
        return n.cheshireReturn === "sleep" ? _sleep(n, now, rand, m) : _wander(n, now, rand, m)
    case "press":
        n.hopping = false; n.watchUntil = -1; n.slowSince = -1; n.peek = null; n.cheshireUntil = -1
        return _to(n, "held", now)
    case "release":
        if (n.state !== "held") return n
        if ((ev.speed || 0) > FLING_SPEED && !rm) return _to(n, "flung", now)
        if (!n.pointerIn) n.watchUntil = now + WATCH_MS       // pointer already gone: watch, then wander
        return _to(n, "curious", now)
    case "settled":
        if (n.state !== "flung") return n
        return n.pointerIn ? _to(n, "curious", now) : _wander(n, now, rand, m)
    case "hopStart":
        if (n.state === "wander") n.hopping = true
        return n
    case "hopDone":
        if (n.state !== "wander") return n
        n.hopping = false; n.hops -= 1; n.homeward = n.hops === 1
        return n.hops <= 0 ? _sleep(n, now, rand, m) : n
    case "gate":
        n.paused = !!ev.blocked
        return n
    case "nudge":                                  // something to tell you (an agent needs you): wake and look out for 4 s
        if (n.paused || n.state === "held" || n.state === "flung" || n.state === "peek" || n.state === "perch") return n
        n.hopping = false; n.still = false; n.watchUntil = now + 4000
        n.tongueAt = rm ? -1 : now
        return _to(n, "curious", now)
    case "tick":
        if (n.paused) return n
        if (n.state === "cheshire" && n.cheshireUntil >= 0 && now >= n.cheshireUntil) {
            n.cheshireUntil = -1
            return n.pointerIn ? _to(n, "curious", now) : (n.cheshireReturn === "sleep" ? _sleep(n, now, rand, m) : _wander(n, now, rand, m))
        }
        if (n.state === "sleep") return !rm && now >= n.nextWakeAt ? _wander(n, now, rand, m) : n
        if ((n.state === "curious" || n.state === "wander") && !n.pointerIn && !n.hopping && now - n.lastPointerAt >= SLEEP_AFTER)
            return _sleep(n, now, rand, m)
        if (n.state === "curious" && !n.pointerIn && n.watchUntil >= 0 && now >= n.watchUntil && !rm)
            return _wander(n, now, rand, m)
        return n
    }
    return n
}

function wantsFrames(b, opts) {
    if (b.paused || (opts && opts.reducedMotion)) return false
    return (b.state === "curious" && !b.still) || b.state === "petted" || b.state === "held" || b.state === "flung"
        || b.state === "cheshire" || (b.state === "wander" && b.hopping)
}
