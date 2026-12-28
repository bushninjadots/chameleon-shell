#!/usr/bin/env node
// ink-level-check — what keeps the ink light: every grain shader draws its quads without slivers between them
// (components/shaders/grain.glsl), no mesh outgrows its vertices, and layout.inkLevel (services/InkLevel.qml) reaches
// every ink effect, on the desktop and on the lock.
import { readFileSync, readdirSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
let fails = 0
const ok = (name, good) => { console.log((good ? "ok   " : "FAIL ") + name); if (!good) fails++ }

// ── the shaders ──
const grainy = ["album-ink", "cybergirl-grains", "cybergirl-smoke", "helix-ink", "games-ink", "ink-grains", "inkform-field", "inkform-pull", "inkhold", "inkline-hop", "inkline-line", "inkline-pour", "inkseal-clock", "inkseal-ring",
    "inkwell-stir", "inkwell-turn", "news-words", "notch-storm", "notes-fly", "overview-ink", "sleeper-breath", "sleeper-grains", "visuals-storm"]
const verts = readdirSync(new URL("../components/shaders/", import.meta.url)).filter(f => f.endsWith(".vert"))
ok("every shader that numbers its grains by column is listed here", verts.filter(f => /grain|mod\(col/.test(read("components/shaders/" + f)) && /qt_MultiTexCoord0\.x/.test(read("components/shaders/" + f)))
    .every(f => grainy.includes(f.slice(0, -5)) || f === "helix.vert"))
for (const f of grainy) {
    const s = read(`components/shaders/${f}.vert`)
    ok(`${f}: three columns a grain`, s.includes('#include "grain.glsl"') && /floor\(\w+ \/ 3\.0\)/.test(s) && /grainCorner\(/.test(s) && !/mod\(col, 2\.0\)/.test(s))
}

// ── the meshes ── a mesh of n x 1 has 2 (n + 1) vertices
const S = {}
vm.runInNewContext(read("lock/Sleeper.js").replace(/^\.pragma library/m, ""), S)
const num = (file, name) => Number((read(file).match(new RegExp(`property int ${name}: (\\d+)`)) || [])[1])
const grains = {
    InkFlight: num("modules/inkfx/InkFlightItem.qml", "part"), NotesTurn: num("modules/notes/NotesTurn.qml", "grains") / 2, NotesFly: num("modules/notes/NotesFly.qml", "grains") / 2,
    GamesFlow: num("modules/widgets/games/GamesFlow.qml", "part"), Visuals: num("modules/visuals/VisualsLayer.qml", "part"), LyricsCloud: num("modules/widgets/lyrics/LyricsCloud.qml", "part"), InkwellTurn: num("modules/inkwell/InkwellTurn.qml", "grains") / 2, InklinePour: num("modules/inkline/InklinePour.qml", "limit"), SealPicture: num("lock/SealPicture.qml", "limit") / 2, Sleeper: S.BLOCK / 2
}
for (const [k, n] of Object.entries(grains)) ok(`${k}: ${n} grains fit one mesh`, n > 0 && n <= 10922)
ok("the two halves of a block are drawn", JSON.stringify(S.meshes([0, 9])) === JSON.stringify([[0, 0], [0, 8000], [9, 0], [9, 8000]]))
ok("light ink draws about half of the figure", S.draws(760, 28, 0.5).length <= S.draws(760, 28).length * 0.55 && S.draws(760, 28, 0.5).length > 0 && S.draws(200, 28, 0.5).length > 0)

// ── the setting ──
const level = read("services/InkLevel.qml")
ok("full unless it says otherwise", /inkLevel: "full"/.test(read("services/state/LayoutState.qml")) && /: "full"\n/.test(level) && /inkLevel: \["full", "light", "off"\]/.test(read("services/state/StateValidator.js")))
ok("off is the plain way of less motion", /plain: Theme\.reducedMotion \|\| off/.test(level))
for (const [f, re] of Object.entries({
    "modules/launcher/InkformPull.qml": /allowed: .*root\.lively\s+readonly property bool lively: !InkLevel\.plain/, "modules/notes/NotesTurn.qml": /plain: InkLevel\.plain/, "modules/notes/NotesFly.qml": /plain: InkLevel\.plain/, "modules/radio/RadioStage.qml": /plain: InkLevel\.plain/, "services/InkFlight.qml": /able: !InkLevel\.plain/,
    "modules/widgets/LyricsWidget.qml": /inked: .*!InkLevel\.plain/, "modules/widgets/GamesWidget.qml": /inked: .*!InkLevel\.plain/, "modules/widgets/WeekWidget.qml": /inked: .*!InkLevel\.plain/, "modules/widgets/week/WeekDots.qml": /InkLevel\.share/,
    "modules/widgets/SongsWidget.qml": /inked: .*!InkLevel\.plain/, "modules/widgets/WikiWidget.qml": /inked: .*!InkLevel\.plain/, "modules/widgets/music/InkPicture.qml": /InkLevel\.share/,
    "modules/inkwell/InkwellPlayer.qml": /!root\.animate \|\| InkLevel\.off[\s\S]*root\.animate && !InkLevel\.off/, "modules/inkwell/InkwellStir.qml": /!InkLevel\.off/,
    "modules/bar/InklineMount.qml": /on: .*!InkLevel\.off/,     "modules/inkline/InklineState.qml": /on: .*!InkLevel\.off/, "modules/widgets/vis/VisHelixFace.qml": /plain: .*InkLevel\.off/, "modules/activity/ActivityVisual.qml": /storm: .*!InkLevel\.off/, "modules/WindowInk.qml": /enabled: .*!InkLevel\.plain/,
    "modules/visuals/VisualsState.qml": /V\.step\(.*, 0, InkLevel\.off\)/, "modules/DropInk.qml": /motionAllowed: !InkLevel\.plain/, "modules/launcher/InkformCanvas.qml": /liveMotion: .*!InkLevel\.plain/, "components/SilkField.qml": /suspended: .*InkLevel\.off/,
    "services/ContextProfile.qml": /pointerInkOverride: .*InkLevel\.off/, "modules/overview/canvas/CanvasOverview.qml": /overviewInkMode: .*InkLevel\.off/, "modules/overview/room/RoomOverview.qml": /ink: !InkLevel\.plain[\s\S]*dustSteps: !ink \? 0 : .*InkLevel\.light/, "shell.qml": /!InkLevel\.off.*AshHost/, "services/AlbumInk.qml": /on: .*!InkLevel\.off/,
    "lock/InkSeal.qml": /inked: gpu && inkLevel !== "off"[\s\S]*still: reducedMotion \|\| !inked/, "lock/LockAuth.qml": /auth\.inkLevel = layout\.inkLevel/, "lock/shell.qml": /inkLevel: pamAuth\.inkLevel[\s\S]*pamAuth\.ready\(\)/
})) ok(`${f} follows it`, re.test(read(f)))
for (const f of ["modules/notes/NotesTurn.qml", "modules/notes/NotesFly.qml", "modules/widgets/lyrics/LyricsCloud.qml", "modules/widgets/games/GamesFlow.qml", "modules/inkwell/InkwellTurn.qml", "modules/inkfx/InkFlightItem.qml", "modules/sleeper/SleeperLayer.qml", "modules/sleeper/CybergirlLayer.qml", "modules/sleeper/AlbumInkLayer.qml", "modules/activity/ActivityVisual.qml", "modules/visuals/VisualsLayer.qml"])
    ok(`${f} draws fewer grains when light`, /InkLevel\.share/.test(read(f)))
ok("a drawn wallpaper stays without ink", /standing: true/.test(read("modules/wallpaper/ProceduralWallpaperContent.qml")))
console.log(fails ? `${fails} failed` : "ink-level-check: ok")
process.exit(fails ? 1 : 0)
