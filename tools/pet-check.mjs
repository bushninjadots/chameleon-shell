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
const ok = (name, cond) => { if (!cond) { fails++; console.log("FAIL " + name) } }

// ── physics ──
const P = load("PetPhysics.js", ["create", "step", "deform", "eyes", "atRest"])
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

// ── behaviour (Task 2) ──
if (existsSync(fileURLToPath(new URL("../modules/pet/PetBrain.js", import.meta.url))) || process.env.PET_BRAIN) {
    const R = load("PetBrain.js", ["initial", "next", "wantsFrames"])
    globalThis.__brain = R
}

console.log(fails ? fails + " failing" : "all cases pass")
process.exit(fails ? 1 : 0)
