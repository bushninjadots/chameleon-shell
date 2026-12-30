#!/usr/bin/env node
// prism-check — sanity cases for modules/bar/PrismMath.js (chameleon-66b prism island).
// Run: node tools/prism-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = readFileSync(fileURLToPath(new URL("../modules/bar/PrismMath.js", import.meta.url)), "utf8")
const P = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(P, { FEELS, FACE_TEMPLATES, DEFAULT_FACES, WING_TEMPLATES, cleanFaces, wingFaces, wingsFor, cornerKeys, feel, mod, step, front, rel, apothem, targetFor, advance, widthAt })", { P, Math })

let fails = 0
const ok = (cond, msg) => { if (!cond) { fails++; console.log("FAIL", msg) } }
const near = (a, b, e = 1e-6) => Math.abs(a - b) <= e

ok(P.front(0, 4) === 0 && P.front(90, 4) === 1 && P.front(-90, 4) === 3 && P.front(720 + 180, 4) === 2, "front index wraps")
ok(near(P.rel(1, 0, 4), 90) && near(P.rel(3, 0, 4), -90) && near(P.rel(0, 0, 1), 0), "rel angle signs")
ok(near(P.targetFor(3, 0, 4, 0), -90), "shortest way to face 3 is backwards")
ok(near(P.targetFor(3, 0, 4, 1), 270), "forced forward roll")
ok(near(P.targetFor(1, 360, 4, 0), 450), "target keeps continuity past a full turn")
ok(near(P.apothem(30, 4), 15) && P.apothem(30, 2) === 0, "apothem")
ok(near(P.widthAt(0, [100, 200]), 100) && near(P.widthAt(90, [100, 200, 300, 400]), 200) && near(P.widthAt(45, [100, 200, 300, 400]), 150), "width interpolation")
ok(P.feel("nope") === P.FEELS.snappy, "unknown feel falls back to snappy")

for (const name of Object.keys(P.FEELS)) {   // every feel settles on its target within 3 s
    const s = { x: 0, v: 0, t: 90, free: false }
    let t = 0
    while (P.advance(s, 1 / 60, P.feel(name), 4) && t < 3) t += 1 / 60
    ok(near(s.x, 90) && t < 3, "feel " + name + " settles (" + t.toFixed(2) + " s)")
}
{   // the end of a roll that nobody can see asks for no frames, and what is cut off is under a twentieth of a pixel
    const s = { x: 0, v: 0, t: 120, free: false }
    let n = 0, last = 0
    while (n < 200) { last = s.x; n++; if (!P.advance(s, 1 / 60, P.feel("snappy"), 3)) break }
    ok(n <= 32 && s.x === 120, "a roll rests within 32 frames (" + n + ")")
    ok(Math.abs(120 - last) < 0.3, "and does not jump there (" + (120 - last).toFixed(2) + " degrees)")
    const strip = readFileSync(new URL("../modules/bar/PrismStrip.qml", import.meta.url), "utf8")
    ok(/onPointChanged: \{[^}]*x === seenX\) return/.test(strip), "a pointer that rests on the prism asks for no frames")
}
{   // a fling coasts, then lands exactly on a face
    const s = { x: 0, v: 900, t: 0, free: true }
    let t = 0
    while (P.advance(s, 1 / 60, P.feel("snappy"), 4) && t < 6) t += 1 / 60
    ok(near(P.mod(s.x, 90), 0) && s.x > 0, "fling lands on a detent (" + s.x.toFixed(1) + ")")
}
// wings: templates minus what the centre shows; the section's own modules join the first face; no repeats
{
    const pcfg = { faces: [{ name: "NOW", keys: ["clock", "notifications"] }, { name: "SYS", keys: ["net", "volume", "battery", "tray"] }] }
    const w = P.wingsFor(pcfg, ["player", "title"], ["settings", "volume"])
    const L = w.left.flatMap(f => f.keys), R = w.right.flatMap(f => f.keys)
    ok(!L.includes("tray") && !R.includes("net") && !R.includes("notifications"), "wings skip modules the centre shows")
    ok(w.left[0].name === "GO" && w.left[0].keys[0] === "player", "left section modules join the first wing face")
    ok(L.filter(k => k === "title").length === 1, "a module the section and a template share appears once")
    ok(R.includes("settings") && !R.includes("volume"), "right wing keeps its own section modules, minus the centre's")
    ok(!L.some(k => R.includes(k)), "left and right wings never repeat a module")
    ok(w.right.every(f => f.keys.length > 0), "empty template faces are dropped")
    const wc = P.wingsFor(pcfg, [], [], P.cornerKeys({ tl: ["launcher"], br: ["shot"] }))
    ok(!wc.left.flatMap(f => f.keys).includes("launcher") && !wc.right.flatMap(f => f.keys).includes("shot"), "wings skip modules placed in a screen corner")
    const own = P.wingFaces("left", { wings: { left: { faces: [{ name: "MINE", keys: ["clock", 7] }] } } }, [], [])
    ok(own.length === 1 && own[0].name === "MINE" && own[0].keys.length === 1, "configured wing faces win, cleaned")
    const none = P.wingFaces("right", { faces: [{ name: "ALL", keys: ["net", "volume", "battery", "notifications", "updates", "herdr", "shot", "record", "colorpick", "tray", "settings"] }] }, [], [])
    ok(none.length === 1 && none[0].keys.length === 0, "a wing with nothing left gets one empty face")
}
console.log(fails ? fails + " prism check(s) failed" : "prism checks ok")
// every template / default key is a real bar module (ModuleCatalog.js names)
{
    const cat = readFileSync(new URL("../modules/bar/ModuleCatalog.js", import.meta.url), "utf8");
    for (const f of P.FACE_TEMPLATES.concat(P.DEFAULT_FACES, P.WING_TEMPLATES.left, P.WING_TEMPLATES.right)) {
        if (f.name.length > 10) throw new Error("face name over 10 chars: " + f.name);
        for (const k of f.keys) if (!new RegExp("[{ ,]" + k + ": \"bar/").test(cat)) throw new Error("unknown module key in face " + f.name + ": " + k);
    }
}
process.exit(fails ? 1 : 0)
