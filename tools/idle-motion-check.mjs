#!/usr/bin/env node
// idle-motion-check — source guards for "zero continuous animation at rest" (DESIGN.md §5, PRODUCT.md "costs nothing
// when unseen"): cues that must stay finite, frame loops that must not run on mere hover, polls that must stop.
// Run: node tools/idle-motion-check.mjs
import { readFileSync } from "node:fs"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
let fails = 0
const check = (name, ok) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name) } }

// 1. Herdr reticle: a finite breath, restarted on a new mode, never Animation.Infinite
{
    const s = read("components/HerdrReticle.qml")
    check("HerdrReticle has no infinite loop", !/Animation\.Infinite/.test(s))
    check("HerdrReticle breath count is finite (working 3, needs 5)", /breaths: mode === "needs" \? 5 : 3/.test(s) && /loops: root\.breaths/.test(s))
    check("HerdrReticle restarts on mode change and holds at full opacity", /onModeChanged: cue\(\)/.test(s) && /glyph\.opacity = 1/.test(s))
}

process.exit(fails ? 1 : 0)
