#!/usr/bin/env node
// pet-check — cases for modules/pet/PetPhysics.js and modules/pet/PetBrain.js (desk pet "Cham").
// Run: node tools/pet-check.mjs   (exit 1 on any failure)
import { readFileSync, existsSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const load = (rel, names) => {
    const path = fileURLToPath(new URL("../modules/pet/" + rel, import.meta.url))
    const src = readFileSync(path, "utf8")
    const out = {}
    vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") + "\n;Object.assign(out, { " + names.join(", ") + " })", { out, Math, Object, Number })
    return out
}

let fails = 0
const ok = (name, cond, got) => { if (!cond) { fails++; console.log("FAIL " + name + (got === undefined ? "" : "  got: " + JSON.stringify(got))) } }

// ── physics ──
const P = load("PetPhysics.js", ["create", "step", "deform", "eyes", "atRest", "hop", "groundY"])
const B = { w: 280, h: 180, r: 22 }
// spring settles on its target within 2 s at 60 fps
let s = P.create(20, 20); for (let i = 0; i < 120; i++) s = P.step(s, 1/60, { mode: "spring", target: { x: 140, y: 90 }, bounds: B })
ok("spring reaches target", Math.hypot(s.x - 140, s.y - 90) < 1 && P.atRest(s))
// edge bounce keeps it inside and loses 60% of the normal speed
s = Object.assign(P.create(250, 90), { vx: 1000 }); s = P.step(s, 1/60, { mode: "free", target: null, bounds: B })
ok("bounce clamps", s.x <= B.w - B.r); ok("bounce reverses at 0.4", s.vx < 0 && Math.abs(s.vx) <= 400 + 1); ok("bounce squashes", s.squashV > 0)
// free flight with friction comes to rest inside the zone
s = Object.assign(P.create(140, 90), { vx: 1500, vy: -900 }); for (let i = 0; i < 300; i++) s = P.step(s, 1/60, { mode: "free", target: null, bounds: B })
ok("fling settles", P.atRest(s)); ok("fling stays inside", s.x >= B.r && s.x <= B.w - B.r && s.y >= B.r && s.y <= B.h - B.r)
// held follows the pointer target tightly
s = P.create(40, 40); for (let i = 0; i < 30; i++) s = P.step(s, 1/60, { mode: "held", target: { x: 200, y: 120 }, bounds: B })
ok("held follows", Math.hypot(s.x - 200, s.y - 120) < 4)
// deform is area-preserving and capped
const d0 = P.deform(P.create(0, 0)); ok("still = round", Math.abs(d0.sx - 1) < 1e-9 && Math.abs(d0.sy - 1) < 1e-9)
const d1 = P.deform(Object.assign(P.create(0, 0), { vx: 5000 })); ok("stretch capped", d1.sx <= 1.6 + 1e-9); ok("area kept", Math.abs(d1.sx * d1.sy - 1) < 0.01)
const d2 = P.deform(Object.assign(P.create(0, 0), { vy: 450 })); ok("stretch follows velocity angle", Math.abs(d2.angle - 90) < 1e-6 && d2.sx > 1)
// eyes: both track a pointer; with none, they diverge (the chameleon look)
const e1 = P.eyes([0, 0], { x: 0, y: 0 }, { x: 100, y: 0 }, 1); ok("eyes turn to pointer", Math.abs(e1[0]) < 0.05 && Math.abs(e1[1]) < 0.05)
const e3 = P.eyes([0, 0], { x: 0, y: 0 }, { x: 0, y: 100 }, 1/60); ok("left eye leads right", e3[0] > e3[1] && e3[1] > 0)
const e2 = P.eyes([0, 0], { x: 0, y: 0 }, null, 1); ok("one eye drifts", Math.abs(e2[0] - e2[1]) > 0.3)

// ── v2: gravity and the floor ──
{
    const F = { w: 1920, h: 120, r: 30 }, G = P.groundY(F), run = (s, mode, secs, target) => { for (let i = 0; i < secs * 60; i++) s = P.step(s, 1/60, { mode, target: target || null, bounds: F }); return s }
    ok("groundY is h - r", G === 90)
    let a = run(P.create(400, 30), "air", 2)
    ok("dropped from the top lands on the ground and rests", Math.abs(a.y - G) < 0.5 && a.grounded === true && P.atRest(a, { onFloor: true }))
    let up = run(Object.assign(P.create(1880, 80), { vx: 900, vy: -1400 }), "air", 3)
    ok("fling up near a wall lands inside and stops", up.grounded && Math.abs(up.vy) < 1 && up.x <= F.w - F.r && up.x >= F.r && Math.abs(up.y - G) < 0.5)
    let land = Object.assign(P.create(500, G - 1), { vy: 600 }); land = P.step(land, 1/60, { mode: "air", target: null, bounds: F })
    ok("landing squashes", land.squashV > 0 && land.y <= G)
    let h = P.hop(Object.assign(P.create(300, G), { grounded: true }), 420, 24, 1400)
    ok("hop leaves the ground upward", h.vy < 0 && h.grounded === false)
    h = run(h, "air", 0.45); ok("hop lands near its target", h.grounded && Math.abs(h.x - 420) < 40, [h.x, h.grounded])
    h = run(h, "ground", 1.5, { x: 420, y: 0 }); ok("…then settles on it", Math.abs(h.x - 420) < 3 && P.atRest(h, { onFloor: true }))
    let held = run(P.create(300, 30), "held", 1, { x: 300, y: 30 }); ok("held ignores gravity", Math.abs(held.y - 30) < 2)
    // dragged up against the strip's top: he rests on the edge, no bounce and no squash wobble every frame
    let pin = P.create(300, 60); for (let i = 0; i < 90; i++) pin = P.step(pin, 1/60, { mode: "held", target: { x: 300, y: -200 }, bounds: F })
    ok("held at an edge is calm", pin.y === F.r && Math.abs(pin.vy) < 1e-9 && Math.abs(pin.squash) < 0.01)
    // slow frames (50 ms) no longer overshoot the stiff held spring
    let slow = P.create(100, 60), maxErr = 0
    for (let i = 0; i < 40; i++) { slow = P.step(slow, 0.05, { mode: "held", target: { x: 400, y: 60 }, bounds: F }); if (i > 10) maxErr = Math.max(maxErr, Math.abs(slow.x - 400)) }
    ok("held is stable at 20 fps", maxErr < 1)
    // the look's velocity is smoothed: one jerk of the target doesn't snap the stretch
    let sm = P.step(P.create(300, 60), 1/60, { mode: "held", target: { x: 340, y: 60 }, bounds: F })
    ok("stretch velocity is smoothed", Math.abs(sm.svx) < Math.abs(sm.vx))
    let walk = run(Object.assign(P.create(300, G), { grounded: true }), "ground", 3, { x: 700, y: 0 })
    ok("ground mode settles at target.x on the ground", Math.abs(walk.x - 700) < 1.5 && Math.abs(walk.y - G) < 0.5)
    let stand = run(Object.assign(P.create(300, G), { grounded: true }), "ground", 1)
    ok("standing adds no squash", Math.abs(stand.squash) < 1e-6 && Math.abs(stand.squashV) < 1e-6 && stand.grounded, [stand.squash, stand.squashV])
    ok("airborne is never at rest on the floor", P.atRest(Object.assign(P.create(300, 40), { grounded: false }), { onFloor: true }) === false)
}

// ── v2: floor geometry and colour ──
if (existsSync(fileURLToPath(new URL("../modules/pet/PetFloor.js", import.meta.url)))) {
    const L = load("PetFloor.js", ["keepOuts", "hopTarget", "nearCorner", "covered"])
    const C = load("PetColor.js", ["readable", "camo", "hsl"])
    const scr = { w: 1920, h: 1080 }, floor = { top: 920, h: 120 }
    const fr = { a: { visible: true, x: 100, y: 900 }, b: { visible: false, x: 900, y: 900 }, c: { visible: true, x: 1500, y: 200 }, d: { visible: true, x: 300, y: 880 } }
    const ko = L.keepOuts(fr, scr, floor, false)
    ok("keep-outs: hidden and off-floor frames ignored, overlaps merged", ko.length === 1 && ko[0].x0 === 88 && ko[0].x1 === 556, ko)
    ok("keep-outs: decal card on the left", L.keepOuts({}, scr, floor, true).some(k => k.x0 === 0 && k.x1 === 260))
    let bad = 0
    for (let i = 0; i < 200; i++) { const t = L.hopTarget(600 + (i % 7) * 150, 1920, 30, ko, i / 200, false); if (t < 30 || t > 1890 || ko.some(k => t > k.x0 && t < k.x1)) bad++ }
    ok("hop targets stay on the floor and out of keep-outs", bad === 0, bad)
    const d = L.hopTarget(1000, 1920, 30, [], 0.3, false); ok("hops are 60–220px", Math.abs(d - 1000) >= 60 && Math.abs(d - 1000) <= 220, d)
    ok("home target", L.hopTarget(500, 1920, 30, [], 0.5, true) === 1920 - 30 - 24)
    ok("near corner", L.nearCorner(1700, 1920) === true && L.nearCorner(1500, 1920) === false)
    const cl = [{ at: [0, 40], size: [960, 1000], workspace: { id: 1 } }, { at: [960, 40], size: [960, 500], workspace: { id: 1 } }, { at: [0, 0], size: [1920, 1080], workspace: { id: 2 } }]
    const cv = L.covered(400, cl, floor, 1); ok("covered: the window over the floor point", cv && cv.bottom === 1040 && cv.x0 === 0 && cv.x1 === 960, cv)
    ok("covered: bare floor → null", L.covered(1400, cl, floor, 1) === null)
    ok("covered: other workspaces ignored", L.covered(1400, cl, floor, 2) !== null && L.covered(1400, [cl[2]], floor, 1) === null)
    const lime = { r: 0.72, g: 1, b: 0.17 }, band = c => { const h = C.hsl(c); return h.l >= 0.4 && h.l <= 0.78 && h.s >= 0.35 }
    const rb = C.readable({ r: 0, g: 0, b: 0 }, lime), rw = C.readable({ r: 1, g: 1, b: 1 }, lime)
    ok("readable(black) is in the band", band(rb), C.hsl(rb)); ok("readable(white) is in the band", band(rw), C.hsl(rw))
    ok("grey wallpaper keeps the theme hue", Math.abs(C.hsl(rb).h - C.hsl(lime).h) < 15, [C.hsl(rb).h, C.hsl(lime).h])
    const teal = C.readable({ r: 0.1, g: 0.45, b: 0.42 }, lime); ok("teal stays teal-ish", Math.abs(C.hsl(teal).h - 170) < 30, C.hsl(teal))
    ok("readable(lime) stays lime", Math.abs(C.hsl(C.readable(lime, lime)).h - C.hsl(lime).h) < 10)
    const sur = { r: 0.11, g: 0.12, b: 0.13 }
    ok("night camouflage is deeper", C.hsl(C.camo(lime, sur, true)).l < C.hsl(C.camo(lime, sur, false)).l || C.hsl(C.camo(lime, sur, true)).s < C.hsl(C.camo(lime, sur, false)).s)
}

// ── behaviour ──
if (existsSync(fileURLToPath(new URL("../modules/pet/PetBrain.js", import.meta.url)))) {
    const R = load("PetBrain.js", ["initial", "next", "wantsFrames"])
    const O = { reducedMotion: false }, RM = { reducedMotion: true }
    const go = (b, type, now, extra, opts) => R.next(b, Object.assign({ type }, extra || {}), now, 0.5, opts || O)
    let b = R.initial(0, 0.5)
    ok("starts asleep", b.state === "sleep" && b.nextWakeAt === 40000)
    ok("asleep wants no frames", R.wantsFrames(b, O) === false)
    // sleep + pointerEnter → curious in the same call, with one tongue flick
    let c = go(b, "pointerEnter", 1000)
    ok("enter wakes to curious", c.state === "curious" && c.pointerIn === true && c.tongueAt === 1000)
    ok("curious wants frames", R.wantsFrames(c, O) === true)
    ok("no flick under reduced motion", go(b, "pointerEnter", 1000, null, RM).tongueAt === -1)
    ok("reduced motion: curious wants no frames", R.wantsFrames(c, RM) === false)
    // waking on its own
    ok("sleep tick before wake stays asleep", go(b, "tick", 39999).state === "sleep")
    let w = go(b, "tick", 40000)
    ok("sleep tick at wake → wander", w.state === "wander" && w.hops === 2 && w.hopping === false)
    ok("reduced motion never wanders", go(b, "tick", 40000, null, RM).state === "sleep")
    ok("wander idle wants no frames", R.wantsFrames(w, O) === false)
    let h = go(w, "hopStart", 40100)
    ok("hopping wants frames", h.hopping === true && R.wantsFrames(h, O) === true)
    h = go(h, "hopDone", 40600)
    ok("hop done counts down", h.state === "wander" && h.hops === 1 && h.hopping === false)
    h = go(go(h, "hopStart", 41000), "hopDone", 41500)
    ok("last hop → sleep with a new wake", h.state === "sleep" && h.nextWakeAt === 41500 + 40000)
    // pointer leaves: watch 2 s, then wander
    let l = go(c, "pointerLeave", 5000)
    ok("leave keeps watching", l.state === "curious" && l.pointerIn === false && l.watchUntil === 7000)
    ok("still watching before 2 s", go(l, "tick", 6999).state === "curious")
    ok("after 2 s → wander", go(l, "tick", 7000).state === "wander")
    // grab and fling
    let g = go(c, "press", 2000)
    ok("press → held", g.state === "held" && R.wantsFrames(g, O))
    ok("press works from sleep", go(b, "press", 10).state === "held")
    ok("slow release → curious", go(g, "release", 2100, { speed: 40 }).state === "curious")
    let f = go(g, "release", 2100, { speed: 1200 })
    ok("fast release → flung", f.state === "flung" && R.wantsFrames(f, O))
    ok("settled with pointer in → curious", go(f, "settled", 3000).state === "curious")
    ok("settled with pointer out → wander", go(go(f, "pointerLeave", 2500), "settled", 3000).state === "wander")
    // gating
    let p = go(c, "gate", 1100, { blocked: true })
    ok("gate pauses frames", p.paused === true && R.wantsFrames(p, O) === false)
    ok("ungate resumes", R.wantsFrames(go(p, "gate", 1200, { blocked: false }), O) === true)
    ok("paused never wakes", go(go(b, "gate", 10, { blocked: true }), "tick", 50000).state === "sleep")
    // 30 s with no pointer → sleep (reduced motion: the only way back to sleep)
    let rmc = go(go(b, "pointerEnter", 0, null, RM), "pointerLeave", 1000, null, RM)
    ok("reduced motion keeps watching (no wander)", go(rmc, "tick", 3500, null, RM).state === "curious")
    ok("30 s without pointer → sleep", go(rmc, "tick", 31000, null, RM).state === "sleep")
    ok("pointer inside never sleeps", go(c, "tick", 100000).state === "curious")
    // review fixes: a pet that has caught up with a parked pointer stops its frames; any movement restarts them
    let st = go(c, "still", 3000)
    ok("still: curious with parked pointer wants no frames", st.state === "curious" && R.wantsFrames(st, O) === false)
    ok("moved: frames again", R.wantsFrames(go(st, "moved", 3100), O) === true)
    ok("still only applies to curious", R.wantsFrames(go(g, "still", 2050), O) === true)
    ok("enter clears still", go(go(st, "pointerLeave", 3200), "pointerEnter", 3300).still === false)
    // review fixes: a release after the pointer left starts the watch, so it can't stay curious forever
    let gl = go(go(c, "press", 2000), "pointerLeave", 2050)
    let rl = go(gl, "release", 2100, { speed: 10 })
    ok("release with pointer gone starts the watch", rl.state === "curious" && rl.watchUntil === 2100 + 2000)
    ok("…and then wanders", go(rl, "tick", 4100).state === "wander")

    // ── v2 personality ──
    const R2 = load("PetBrain.js", ["initial", "next", "wantsFrames", "mood"])
    const day = R2.mood(14), night = R2.mood(23), morning = R2.mood(8)
    ok("moods by hour", day.name === "day" && night.name === "night" && morning.name === "morning" && R2.mood(5).name === "night" && R2.mood(11).name === "day")
    ok("night wakes 2.5× later", R2.initial(0, 0.5, night).nextWakeAt === 2.5 * R2.initial(0, 0.5, day).nextWakeAt)
    ok("night: one hop", R2.next(R2.initial(0, 0.9, night), { type: "tick" }, 200000, 0.9, { mood: night }).hops === 1)
    ok("morning: up to 4 hops", R2.next(R2.initial(0, 0.99, morning), { type: "tick" }, 200000, 0.99, { mood: morning }).hops === 4)
    ok("camouflage values", night.camoMix === 0.92 && night.camoOpacity === 0.35 && day.camoMix === 0.85 && day.camoOpacity === 0.45)
    const g2 = (b, type, now, extra, opts) => R2.next(b, Object.assign({ type }, extra || {}), now, 0.5, opts || O)
    let cu = g2(R2.initial(0, 0.5), "pointerEnter", 1000)
    // petting: slow over the head for 600 ms
    let pe = g2(cu, "slowOver", 2000); ok("slow over head starts counting", pe.state === "curious" && pe.slowSince === 2000)
    ok("not petted before 600 ms", g2(pe, "slowOver", 2599).state === "curious")
    pe = g2(pe, "slowOver", 2600); ok("petted after 600 ms", pe.state === "petted" && R2.wantsFrames(pe, O))
    ok("petted under reduced motion wants no frames", R2.wantsFrames(pe, RM) === false)
    ok("fast pointer ends petting", g2(pe, "fastOrAway", 2700).state === "curious" && g2(pe, "fastOrAway", 2700).slowSince === -1)
    ok("petDone → curious", g2(pe, "petDone", 3600).state === "curious")
    ok("fast pointer resets the count", g2(g2(g2(cu, "slowOver", 2000), "fastOrAway", 2300), "slowOver", 2700).state === "curious")
    // snacks: one flick per 20 s
    let sn = cu, flicks = 0, prevT = sn.tongueAt
    for (let i = 0; i < 5; i++) { sn = g2(sn, "snack", 30000 + i * 400); if (sn.tongueAt !== prevT) { flicks++; prevT = sn.tongueAt } }
    ok("toast burst → one flick", flicks === 1, flicks)
    ok("snack again after 20 s", g2(sn, "snack", 50001).tongueAt === 50001)
    ok("no snack asleep", g2(R2.initial(0, 0.5), "snack", 30000).tongueAt === -1)
    ok("no snack under reduced motion", g2(cu, "snack", 30000, null, RM).tongueAt === cu.tongueAt)
    // peeks
    const cov = { bottom: 1040, x0: 0, x1: 960 }
    let wa = g2(R2.initial(0, 0.5), "tick", 100000)
    const peekAt = (b, now, rand, opts) => R2.next(b, { type: "peekStart", covered: cov }, now, rand, opts || O)
    let pk = peekAt(wa, 100100, 0.1); ok("peek from wander", pk.state === "peek" && pk.lastPeekAt === 100100 && pk.peek.bottom === 1040)
    ok("peek wants no frames (the peek window animates)", R2.wantsFrames(pk, O) === false)
    ok("peekDone → wander", g2(pk, "peekDone", 101700).state === "wander")
    ok("peek only ~60%", peekAt(wa, 100100, 0.6).state === "wander")
    ok("no second peek within 20 s", peekAt(g2(pk, "peekDone", 101700), 120000, 0.1).state === "wander")
    ok("peek again after 20 s", peekAt(g2(pk, "peekDone", 101700), 145200, 0.1).state === "peek")
    ok("no peek asleep / paused / reduced motion", peekAt(R2.initial(0, 0.5), 100100, 0.1).state === "sleep" && peekAt(g2(wa, "gate", 100050, { blocked: true }), 100100, 0.1).state === "wander" && peekAt(wa, 100100, 0.1, RM).state === "wander")
    // homeward: the last hop of a wander goes home
    let hw = g2(R2.initial(0, 0.5), "tick", 100000); ok("multi-hop wander not homeward yet", hw.hops === 2 && hw.homeward === false)
    hw = g2(g2(hw, "hopStart", 100100), "hopDone", 100600); ok("last hop is homeward", hw.hops === 1 && hw.homeward === true)

    // cheshire moments: vanishes to floating googly eyes + grin, returns cleanly
    let ch = R2.next(wa, { type: "cheshireStart" }, 100100, 0.1, O)
    ok("cheshire starts from wander when rand < 0.35", ch.state === "cheshire" && R2.wantsFrames(ch, O) === true)
    ok("cheshire ignores higher rand rolls", R2.next(wa, { type: "cheshireStart" }, 100100, 0.6, O).state === "wander")
    ok("cheshire stays active before cheshireUntil", g2(ch, "tick", ch.cheshireUntil - 1).state === "cheshire")
    let chDone = g2(ch, "tick", ch.cheshireUntil)
    ok("cheshire returns to wander at cheshireUntil", chDone.state === "wander")
    ok("cheshire respects 35s cooldown", R2.next(chDone, { type: "cheshireStart" }, ch.cheshireUntil + 1000, 0.1, O).state === "wander")
    let chForce = R2.next(cu, { type: "cheshireStart", force: true }, 20000, 0.9, O)
    ok("forced cheshire works from curious", chForce.state === "cheshire" && chForce.pointerIn === true)
    let chEnter = g2(ch, "pointerEnter", ch.cheshireUntil - 500)
    ok("pointerEnter keeps cheshire grinning with tongue flick", chEnter.state === "cheshire" && chEnter.tongueAt === ch.cheshireUntil - 500)
    ok("press exits cheshire to held", g2(chForce, "press", 21000).state === "held")
    ok("no cheshire under reducedMotion or paused",
        R2.next(wa, { type: "cheshireStart", force: true }, 100100, 0.1, RM).state === "wander"
        && R2.next(g2(wa, "gate", 100050, { blocked: true }), { type: "cheshireStart", force: true }, 100100, 0.1, O).state === "wander")
}

// ── vitals (PetVitals.js) and the nudge ──
{
    const V = load("PetVitals.js", ["condition", "tune", "tint", "decay", "petted", "dayOf", "hotStep"])
    ok("hotStep hysteresis", V.hotStep(false, 0.9) && V.hotStep(true, 0.75) && !V.hotStep(false, 0.75) && !V.hotStep(true, 0.6))
    ok("hot flag wins over cpu", V.condition({ battery: 1, cpu: 0.1, hot: true }).kind === "hot")
    const base = { battery: 0.8, discharging: true, cpu: 0.2, dnd: false, playing: false, wasHot: false }
    const c = (o) => V.condition(Object.assign({}, base, o))
    ok("calm = ok", c({}).kind === "ok")
    ok("dnd wins", c({ dnd: true, battery: 0.05, cpu: 0.99, playing: true }).kind === "dnd")
    ok("low battery = tired", c({ battery: 0.1 }).kind === "tired" && c({ battery: 0.1 }).droopy)
    ok("charging is not tired", c({ battery: 0.1, discharging: false }).kind !== "tired")
    ok("busy cpu = hot", c({ cpu: 0.9 }).panting)
    ok("hot has hysteresis", c({ cpu: 0.75, wasHot: true }).kind === "hot" && c({ cpu: 0.75 }).kind === "ok")
    ok("music = dance", c({ playing: true }).dancing)
    ok("unknown battery is fine", c({ battery: -1 }).kind === "ok")
    ok("null = ok", V.condition(null).kind === "ok")
    const m = { wakeScale: 1, camoMix: 0.85 }
    ok("tired sleeps longer", V.tune(m, c({ battery: 0.1 }), 0).wakeScale > 2)
    ok("fond wakes sooner", V.tune(m, c({}), 90).wakeScale < V.tune(m, c({}), 0).wakeScale)
    ok("tune keeps other mood keys", V.tune(m, c({}), 0).camoMix === 0.85)
    ok("petted tints primary", V.tint("petted", c({})).key === "primary")
    ok("idle has no tint", V.tint("wander", c({})).amount === 0)
    ok("busy CPU darkens", V.tint("wander", c({ cpu: 0.95 })).key === "dark")
    ok("excited flushes primary", V.tint("wander", c({}), true).key === "primary" && V.tint("wander", c({}), true).amount > 0.5)
    ok("struggling beats excited", V.tint("wander", c({ battery: 0.05, discharging: true }), true).key === "dark")
    ok("asleep is pale", V.tint("sleep", c({})).key === "pale")
    let mem = { affection: 10, lastDay: 100, todayGain: 0 }
    for (let i = 0; i < 20; i++) mem = V.petted(mem, 100)
    ok("daily gain capped at 21", mem.affection === 31 && mem.todayGain === 21)
    ok("next day petting counts again", V.petted(mem, 101).affection === 34)
    ok("days away decay", V.decay({ affection: 50, lastDay: 100, todayGain: 5 }, 106).affection === 30)
    ok("affection stays 0..100", V.decay({ affection: 500, lastDay: 1 }, 1).affection === 100 && V.decay({ affection: 5, lastDay: 1 }, 99).affection === 0)
    ok("first run starts today", V.decay({}, 50).lastDay === 50)
    const R3 = load("PetBrain.js", ["initial", "next", "wantsFrames", "mood"])
    const O3 = { reducedMotion: false, mood: R3.mood(12) }
    const sl = R3.initial(1000, 0.5, O3.mood)
    const nu = R3.next(sl, { type: "nudge" }, 2000, 0.5, O3)
    ok("nudge wakes him curious", sl.state === "sleep" && nu.state === "curious" && nu.watchUntil === 6000)
    ok("nudge ignored while paused", R3.next(R3.next(sl, { type: "gate", blocked: true }, 1500, 0.5, O3), { type: "nudge" }, 2000, 0.5, O3).state === "sleep")
}

// perch: up under the prism instead of a hop, at most every 4 min, never while paused / asleep / mid-hop
{
    const R4 = load("PetBrain.js", ["initial", "next", "wantsFrames", "mood"])
    const O4 = { reducedMotion: false, mood: R4.mood(12) }
    const awake = R4.next(R4.initial(0, 0.5, O4.mood), { type: "tick" }, 1e9, 0.5, O4)
    const wander = awake.state === "wander" ? awake : Object.assign({}, awake, { state: "wander", hopping: false })
    const up = R4.next(wander, { type: "perchStart" }, 1e9, 0.1, O4)
    ok("perchStart (lucky roll) climbs up", up.state === "perch", up.state)
    ok("perchStart (unlucky roll) stays down", R4.next(wander, { type: "perchStart" }, 1e9, 0.9, O4).state === "wander")
    ok("no second perch within 4 min", R4.next(R4.next(up, { type: "perchDone" }, 1e9 + 1000, 0.5, O4), { type: "perchStart" }, 1e9 + 60000, 0.0, O4).state === "wander")
    ok("force perches even on an unlucky roll", R4.next(wander, { type: "perchStart", force: true }, 1e9, 0.99, O4).state === "perch")
    ok("never perches mid-hop", R4.next(Object.assign({}, wander, { hopping: true }), { type: "perchStart", force: true }, 1e9, 0, O4).state === "wander")
    ok("never perches while paused", R4.next(Object.assign({}, wander, { paused: true }), { type: "perchStart", force: true }, 1e9, 0, O4).state === "wander")
    ok("never perches asleep", R4.next(R4.initial(0, 0.5, O4.mood), { type: "perchStart", force: true }, 10, 0, O4).state === "sleep")
    ok("perched: nudge and snack leave him up", R4.next(up, { type: "nudge" }, 1e9 + 10, 0.5, O4).state === "perch" && R4.next(up, { type: "snack" }, 1e9 + 10, 0.5, O4).tongueAt === up.tongueAt)
    ok("perched: no frame loop on the floor", !R4.wantsFrames(up, O4))
    ok("perchDone drops him back to wandering", R4.next(up, { type: "perchDone" }, 1e9 + 30000, 0.5, O4).state === "wander")
    ok("after a trip he stays out a while (not straight home)", (() => { const d = R4.next(up, { type: "perchDone" }, 1e9 + 30000, 0, O4); return d.hops >= 3 && !d.homeward })())
}

console.log(fails ? fails + " failing" : "all cases pass")
process.exit(fails ? 1 : 0)
