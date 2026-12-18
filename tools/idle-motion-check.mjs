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

// 2. Corner reactor: the frame loop follows pointer motion and unsettled springs, not mere hover presence
{
    const s = read("modules/reactor/ReactorContent.qml")
    const run = (s.match(/FrameAnimation \{[\s\S]*?running: ([^\n]*)/) || [])[1] || ""
    check("reactor frames are not gated on pointerIn", run.length > 0 && !/pointerIn/.test(run))
    check("reactor frames run while the pointer settles", /pointerSettling/.test(run))
    check("pointer events start settling", /onHoveredChanged: \{ root\.pointerSettling = true/.test(s) && /root\.mouseVX = v\.x; root\.mouseVY = v\.y\n\s*root\.pointerSettling = true/.test(s))
    check("settling ends once the pointer is still", /if \(root\.pointerSettling && Math\.hypot\(root\.mouseVX, root\.mouseVY\) < 2\) root\.pointerSettling = false/.test(s))
    check("settled compares lean / plume with their pointer targets", /Math\.abs\(root\.plumeA - root\.plumeT\) < 0\.01/.test(s) && /Math\.abs\(root\.leanX - root\.leanTX\) < 0\.05/.test(s))
    check("ReactorContent stays within 350 lines", s.split("\n").length - (s.endsWith("\n") ? 1 : 0) <= 350)
}

// 3. Lofi chip: no forever poll; stat only while its bar is on screen and the state file is absent
{
    const s = read("modules/bar/LofiModule.qml")
    const run = (s.match(/Timer \{[\s\S]*?running: ([^\n]*)/) || [])[1] || ""
    check("LofiModule poll is not always running", run.length > 0 && run.trim() !== "true")
    check("LofiModule polls only on screen and while the file is absent", /root\.onScreen/.test(run) && /root\.state === null/.test(run))
    check("LofiModule re-reads when it comes back on screen", /onOnScreenChanged: if \(onScreen\) stateFile\.reload\(\)/.test(s))
}

// 4. No width/height Behaviors where they fire every audio frame or on every content update (AGENTS.md: animate
//    opacity / Translate / scale, never width / height)
{
    for (const f of ["modules/widgets/vis/VisHorizonFace.qml", "modules/widgets/vis/VisRadialFace.qml", "modules/bar/DynamicPillHost.qml"]) {
        const s = read(f)
        check(f.split("/").pop() + " has no width/height Behavior", !/Behavior on (width|height|implicitWidth|implicitHeight)\b/.test(s))
    }
    const h = read("modules/widgets/vis/VisHorizonFace.qml"), r = read("modules/widgets/vis/VisRadialFace.qml")
    check("vis faces drive bars with Scale transforms", (h.match(/transform: Scale \{/g) || []).length >= 3 && /transform: Scale \{/.test(r) && /Behavior on scale/.test(r))
    const p = read("modules/bar/DynamicPillHost.qml")
    check("pill size animates only while morphing (mode / expand / popout)", /if \(root\.morphing && Theme\.animMs\(240\) > 0\)/.test(p)
        && /onModeChanged: beginMorph\(\)/.test(p) && /onExpandedChanged: beginMorph\(\)/.test(p) && /onPopoutOpenChanged: \{ beginMorph\(\)/.test(p))
    check("pill size changes are applied after the event's handlers", /onTargetWChanged: Qt\.callLater\(root\.syncSize\)/.test(p))
}

// 5. Launcher activity gate must not starve the ink canvas of hover (Qt 6.12: a HoverHandler on an item stacked above
//    the canvas blocks hover below it even with blocking: false; the handler lives on the stage, an ancestor)
{
    const s = read("modules/launcher/InkformActivity.qml")
    check("InkformActivity hover handler is parented to the stage", /HoverHandler \{[^}]*parent: activity\.stage/.test(s))
    check("InkformActivity is not stacked above the canvas", !/^\s*z:\s*[1-9]/m.test(s))
}

process.exit(fails ? 1 : 0)
