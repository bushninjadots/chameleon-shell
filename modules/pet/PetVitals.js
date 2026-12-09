.pragma library
// PetVitals — how the computer makes Cham feel (pure; checked by tools/pet-check.mjs). DeskPet's PetVitalsHost feeds it
// the battery, CPU, Do Not Disturb, music and herdr state and applies the result: a condition, the wake / hop pace
// folded into PetBrain's mood, a mood tint key, and the affection memory kept in hud.pet.

var LOW_BATTERY = 0.15, HOT_CPU = 0.85, COOL_CPU = 0.7

// v: { battery: 0..1 or -1, discharging, cpu: 0..1, dnd, playing, wasHot } → { kind, wakeScale, droopy, panting, dancing, zz }
// (or pass hot: true/false from hotStep, which keeps the hysteresis outside any binding)
function hotStep(wasHot, cpu) { return cpu >= (wasHot ? COOL_CPU : HOT_CPU) }
// priority: dnd > tired (low battery) > hot (busy CPU, with hysteresis) > dance (music) > ok
function condition(v) {
    var out = { kind: "ok", wakeScale: 1, droopy: false, panting: false, dancing: false, zz: false }
    if (!v) return out
    var hot = v.hot !== undefined ? !!v.hot : v.cpu >= (v.wasHot ? COOL_CPU : HOT_CPU)   // hot: the host's own hysteresis
    if (v.dnd) { out.kind = "dnd"; out.zz = true; return out }
    if (v.battery >= 0 && v.battery < LOW_BATTERY && v.discharging) { out.kind = "tired"; out.wakeScale = 2.5; out.droopy = true; return out }
    if (hot) { out.kind = "hot"; out.wakeScale = 1.6; out.panting = true; return out }
    if (v.playing) { out.kind = "dance"; out.wakeScale = 0.6; out.dancing = true; return out }
    return out
}

// PetBrain mood with the condition and affection folded in: a fond pet wakes up to 1.5x sooner
function tune(mood, cond, affection) {
    var a = Math.max(0, Math.min(100, Number(affection) || 0))
    var out = {}
    for (var k in mood) if (Object.prototype.hasOwnProperty.call(mood, k)) out[k] = mood[k]
    out.wakeScale = (mood.wakeScale || 1) * (cond ? cond.wakeScale : 1) * (1 - a / 300)
    return out
}

// mood tint: which theme accent his skin leans toward and how far (prism tokens only; never signal/warning)
// Like a real chameleon his colour is mood, not hiding: dark and dull when the computer struggles (low battery, busy
// CPU), a bright flush for a moment when something good happens (excited: music starts, charger in, a toast), pale asleep.
function tint(state, cond, excited) {
    if (state === "petted") return { key: "primary", amount: 0.45 }
    if (state === "flung") return { key: "primary", amount: 0.3 }
    if (state === "held") return { key: "secondary", amount: 0.3 }
    if (state === "sleep") return { key: "pale", amount: 0.3 }
    if (cond && (cond.kind === "tired" || cond.kind === "hot")) return { key: "dark", amount: 0.5 }
    if (excited) return { key: "primary", amount: 0.55 }
    if (cond && cond.kind === "dance") return { key: "tertiary", amount: 0.25 }
    return { key: "", amount: 0 }
}

// affection 0..100, kept between restarts. Petting adds 3 (at most 21 a day); each day away takes 4 off.
var PET_GAIN = 3, DAY_CAP = 21, DAY_DECAY = 4
function dayOf(ms) { return Math.floor(ms / 86400000) }
function decay(mem, today) {
    var m = { affection: Math.max(0, Math.min(100, Number(mem.affection) || 0)), lastDay: Number(mem.lastDay) || today, todayGain: Number(mem.todayGain) || 0 }
    if (today > m.lastDay) {
        m.affection = Math.max(0, m.affection - DAY_DECAY * (today - m.lastDay - 1))   // a day away; today itself starts fresh
        m.lastDay = today; m.todayGain = 0
    }
    return m
}
function petted(mem, today) {
    var m = decay(mem, today)
    var g = Math.min(PET_GAIN, DAY_CAP - m.todayGain)
    if (g > 0) { m.affection = Math.min(100, m.affection + g); m.todayGain += g }
    return m
}
