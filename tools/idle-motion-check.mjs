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

// 2. Inkwell: the frame loop follows what moves and what plays, not mere hover presence
{
    const s = read("modules/inkwell/InkwellPlayer.qml"), t = read("modules/inkwell/InkwellTurn.qml")
    const run = (s.match(/FrameAnimation \{[\s\S]*?running: ([^\n]*)/) || [])[1] || ""
    check("Inkwell frames are gated on motion, not on the pointer", /root\.animate/.test(run) && /root\.lively/.test(run) && !/hover|over\b/.test(run))
    check("Inkwell draws nothing without animation", /readonly property bool animate: root\.active && root\.visible && !Theme\.reducedMotion && !root\.plain/.test(s))
    check("lively means something is on its way, never that a song plays", /readonly property bool lively: root\.hov !== root\.hovTo \|\| root\.fade < 1 \|\| turn\.busy \|\| lists\.wheel\.busy \|\| root\.late\n/.test(s))
    check("the ink exists only during a turn", /visible: turn\.busy/.test(t) && /model: turn\.busy \? turn\.blocks \* 2 : 0/.test(t) && /if \(to >= 1\) turn\.finish\(\)/.test(t))
    check("a song that plays moves the ring once a second", /id: second\n\s*interval: 1000; repeat: true\n\s*running: root\.active && root\.shown && MprisService\.playing\n/.test(s))
    const d = read("modules/inkwell/InkwellPlatter.qml")
    check("the cover turns only while it plays, or a push runs out, and no window hides it", /goal: MprisService\.playing && !platter\.host\.buried && platter\.host\.face === platter\.host\.art \? I\.SPIN : 0\n/.test(d) && /moving: !platter\.held && !platter\.host\.turn\.song && \(platter\.goal > 0 \|\| platter\.speed !== 0\)\n/.test(d) && /turning: platter\.host\.animate && platter\.host\.shown && platter\.moving\n/.test(d) && (d.match(/running: [^\n]*/g) || []).every(r => r.startsWith("running: platter.turning && ")))
    const v = read("modules/inkwell/InkwellVisual.qml")
    check("the visualiser in the cover runs only while it is chosen and can be seen, and a song plays", /live: visual\.wanted && visual\.host\.animate && visual\.host\.shown && !visual\.host\.buried && MprisService\.playing && !VisualsState\.wanted\n/.test(v) && /active: visual\.wanted\n/.test(v) && /live: visual\.live\n/.test(v))
    const g = read("modules/inkwell/InkwellStir.qml")
    check("the cover's ink moves only until it has healed, never for a pointer that rests on a still cover", /running: stir\.host\.animate && stir\.host\.shown && stir\.busy\n/.test(g) && /feed = stir\.over && \(stir\._moved \|\| stir\.host\.platter\.moving\)\n/.test(g) && /stir\.busy = feed \|\| stir\.marks\.some\(m => m\[2\] > 0\)\n/.test(g))
    check("InkwellPlayer stays within 350 lines", s.split("\n").length - (s.endsWith("\n") ? 1 : 0) <= 350)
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

// The speed and battery audit: what played, drew or asked for nobody
{
    const shell = read("modules/widgets/WidgetShadows.qml"), light = read("services/ShadowLight.qml"), layout = read("services/state/LayoutState.qml")
    check("shadows move with the music only when asked to, for a shadow that is there, in the open", /dances: cfg\.music === true/.test(light) && /rise: true, music: false/.test(layout)
        && /wanted: win\.lit && !win\.buried && win\.dances && ShadowLight\.dances/.test(shell))
    const ctx = read("services/ContextProfile.qml")
    check("on battery the shell saves power without a mode of your own", /batterySaver: true/.test(layout)
        && /saving: selection === "off" && \(ShellState\.layout \|\| \{\}\)\.batterySaver !== false && BatteryWatch\.discharging/.test(ctx) && /saving \? "battery" : selection/.test(ctx))
    check("a session saved on battery does not keep the battery mode", ["services/SessionService.qml", "modules/SetupsPanel.qml"].every(f => /saveCurrent\([^)]*, ContextProfile\.kept\)/.test(read(f))))
    check("a visualiser listens only on screen, and not while saving power", /shouldHold: wanted && levels === null && onScreen && !ContextProfile\.lowMotion/.test(read("components/SpectrumVis.qml")))
    check("a bar that is off has no modules", /active: slot\.barWin\.activeBar !== false/.test(read("modules/bar/BarModuleSlot.qml")))
    const wall = read("modules/wallpaper/ProceduralWallpaper.qml"), content = read("modules/wallpaper/ProceduralWallpaperContent.qml"), gate = read("components/FrameGate.qml")
    check("a live wallpaper draws one picture a step", /FrameGate \{ id: gate; target: win; active: win\.visible && wall\.stepping \}/.test(wall) && /onStepped: gate\.step\(\)/.test(wall)
        && (content.match(/root\.stepped\(\)/g) || []).length === 3)
    check("a clock that stalls does not leave the window frozen", /id: late; interval: 1200; onTriggered: gate\._open\(\)/.test(gate) && /onActiveChanged: if \(!gate\.active && gate\.held\) gate\._open\(\)/.test(gate))
    check("Silk slows down under windows, music or not", /music\.moving && !root\.idle/.test(content))
    check("Inkwell's small cover turns by a Timer, not by a frame loop", /running: platter\.turning && platter\.quick/.test(read("modules/inkwell/InkwellPlatter.qml")))
    for (const f of ["VisHorizonFace", "VisRadialFace"]) {
        const moves = (read("modules/widgets/vis/" + f + ".qml").match(/Behavior on (?!color)[^\n]*/g) || [])
        check(f + ": no animation runs between two sound samples", moves.length > 0 && moves.every(b => /^Behavior on \w+ \{ enabled: face\.motionOn && !face\.isLive;/.test(b)))
    }
    for (const f of ["VisualizerWidget", "MediaOrbWidget"]) check(f + " doesn't listen behind windows", /!root\.buried && !ContextProfile\.lowMotion/.test(read("modules/widgets/" + f + ".qml")))
    check("the system monitor on the desktop asks less often than an open panel", /detailUsers > root\.deskUsers \? 4000 : 10000/.test(read("services/SystemStats.qml")) && /deskUsers/.test(read("modules/widgets/VitalsArcWidget.qml")))
}

process.exit(fails ? 1 : 0)
