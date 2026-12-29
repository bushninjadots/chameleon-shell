#!/usr/bin/env node
// visuals-check — the visualiser screen (modules/visuals/): Visuals.js cases, the layout.visuals schema, its shaders and its
// way in, then an offscreen smoke test that mounts VisualsScreen in a FloatingWindow (PanelWindow has no backend offscreen).
// Offscreen has no graphics card, so there the screen says so and draws nothing; the pictures themselves need tools/preview.sh
// with a real renderer, or a desktop.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, readdirSync, existsSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { isNoDesktopWarning } from "./check-env.mjs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }
const near = (a, b, d = 1e-6) => Math.abs(a - b) < d
const read = p => readFileSync(join(root, p), "utf8")
const load = (p, names) => {
    const o = {}
    vm.runInNewContext(read(p).replace(/^\.(pragma|import).*$/gm, "") + `\n;Object.assign(o, { ${names} })`, { o, console })
    return o
}
const V = load("modules/visuals/Visuals.js", "LOOKS, look, looks, step, rest, hear, vivid, wheel, trail, drawn, reach")
const ids = V.LOOKS.map(l => l.id)

// ── looks ──
ok(ids.length === 9 && new Set(ids).size === 9 && V.LOOKS.every(l => l.name), "nine looks, each with a name")
ok(V.look("silk").id === "silk" && V.look("nope").id === "tunnel" && V.look(undefined).id === "tunnel", "an unknown look is the first one")
ok(V.step("tunnel", 1) === "silk" && V.step("tunnel", -1) === "storm" && V.step("storm", 1) === "tunnel" && V.step("nope", 1) === "tunnel", "the arrows go round")
ok(!V.looks(true).some(l => l.grains) && V.step("skull", 1, true) === "tunnel" && V.step("storm", 0, true) === "tunnel", "without ink there is no Grain storm")

// ── sound ──
{
    const loud = Array(12).fill(0.9), quiet = Array(12).fill(0)
    let s = V.hear(V.rest(), loud, 1 / 60, false)
    ok(s.beat === 0 && s.bands[0] > 0.3, "a kick out of silence is a beat")
    const t = s.time
    for (let i = 0; i < 60; i++) s = V.hear(s, loud, 1 / 60, false)
    ok(s.beat > 0.9 && near(s.bands[5], Math.pow(0.9, 1.5), 0.01) && s.time - t > 1.2, "a held tone is one beat, and loud music runs faster")
    const top = s.bands[0]
    s = V.hear(s, quiet, 1 / 60, false)
    ok(s.bands[0] < top && s.bands[0] > top * 0.8, "bands fall slowly")
    for (let i = 0; i < 120; i++) s = V.hear(s, null, 1 / 60, false)
    ok(s.loud < 0.001 && s.bands.every(Number.isFinite), "no levels is silence")
    let c = V.rest()
    for (let i = 0; i < 120; i++) c = V.hear(c, i % 30 < 5 ? loud : quiet, 1 / 60, true)
    ok(c.beat > 9 - 1e-9 && c.bands.every(b => b < 0.5) && near(c.time - 20, 0.7, 0.01), "calm: no beats, softer, slower: " + JSON.stringify(c))
    let hits = 0, was = 9, b = V.rest()
    for (let i = 0; i < 240; i++) { b = V.hear(b, i % 30 < 4 ? loud : quiet, 1 / 60, false); if (b.beat < was) hits++; was = b.beat }
    ok(hits === 8, "eight kicks in four seconds are eight beats: " + hits)
}

// ── colour and size ──
ok(V.vivid(-1, 0, 0.1).s === 0 && V.vivid(-1, 0, 0.1).h === 0 && V.vivid(0.3, 0.2, 0.1).l >= 0.5 && V.vivid(0.3, 0.2, 0.95).l < 0.7 && V.vivid(0.3, 0.2, 0.5).s === 0.6, "inks glow; grey stays grey")
ok([0, 1, 2].every(i => { const w = V.wheel(1234.5, i); return w.h >= 0 && w.h < 1 }) && !near(V.wheel(0, 0).h, V.wheel(0, 1).h), "all colours")
for (const [w, h, r] of [[1920, 1080, 1], [3840, 2160, 1], [2560, 1440, 1.5], [1080, 1920, 1], [390, 800, 3]]) {
    const t = V.trail(w, h), d = V.drawn(w, h, r, false), l = V.drawn(w, h, r, true)
    ok(near(t.w / t.h, w / h, 0.01) && Math.abs(t.w * t.h - 420000) < 2000, `trails keep the shape of ${w}x${h}`)
    ok(d.w * d.h < 2.11e6 && l.w * l.h < 0.93e6 && near(d.w / d.h, w / h, 0.01), `${w}x${h} is drawn within its limit`)
}
ok(V.trail(320, 320, 102400).w === 320, "the round cover's own picture is small")
ok(V.drawn(1920, 1080, 1, false).w === 1920 && V.reach(0, 0, 30, 40) === 52 && V.reach(15, 20, 30, 40) === 27, "Full HD is drawn as it is; the circle reaches the far corner")

// ── the Skull look ──
{
    const K = load("modules/visuals/Skull.js", "place, rest, step, line, pose, turned, colours, contrast, glide, LAMP, TEETH")
    const m = K.place(1920, 1080), dt = 1 / 60, hush = { beat: 9, low: 0, loud: 0 }, song = { beat: 1, low: 0.5, loud: 0.4 }
    const run = (s, n, heard, p, calm) => { let down = false; for (let i = 0; i < n; i++) { const q = p ? { on: true, down: false, ...(typeof p === "function" ? p(i) : p), was: down } : null; s = K.step(s, heard, q, m, dt, calm); down = q ? q.down : false } return s }
    for (const [w, h] of [[1920, 1080], [3440, 1440], [1080, 1920], [320, 320], [540, 1200]]) {
        const l = K.place(w, h), top = l.middle - l.high / 2, end = l.middle + l.high / 2
        ok(near(l.broad / l.high, w / h, 1e-6) && l.ringY - l.ring > top && 257 + l.hang < end && l.ring * 2 < l.broad, `the skull, its rings and its jaw fit on ${w}x${h}`)
    }
    let s = run(K.rest(), 200, song)
    ok(s.jaw > 0.5 && s.jaw <= 1.06, "music opens the mouth: " + s.jaw)
    const beat = K.step(s, { ...song, beat: 0 }, null, m, dt, false), slow = K.step(s, { ...song, beat: 0 }, null, m, dt, true)
    ok(beat.jawV > s.jawV + 1.5 && slow.jawV < beat.jawV, "a beat drops the jaw, less when calm")
    ok(run(s, 240, hush).jaw < 0.02, "silence shuts it")
    ok(run(s, 120, song, { x: 560, y: 480 }).x > 0.8 && run(s, 120, song, { x: -560, y: 0 }).x < -0.8, "the head follows the pointer")
    ok(Math.abs(run(s, 900, song, { x: 560, y: 480 }).x) < 0.75, "a resting pointer is forgotten")
    const plucked = run(s, 6, song, i => ({ x: -120 + i * 50, y: 330 }))
    ok(Math.abs(K.line(plucked, 0.4) - K.line(run(s, 6, song), 0.4)) > 8, "crossing the line plucks it")
    ok(Math.abs(run(plucked, 400, song).pluck[0]) < 1, "and it comes to rest")
    const loudly = run(s, 2, song, { x: 600, y: -200, down: true })
    ok(loudly.scream > 0.9 && loudly.wave < 0.05 && !loudly.held, "a click is a scream")
    const teeth = K.TEETH + m.hang * s.jaw, pull = run(s, 40, song, i => ({ x: 40, y: teeth + Math.min(i, 20) * 10, down: true }))
    ok(pull.held && pull.jaw > s.jaw + 0.1 && pull.jaw <= 1.06, "the jaw can be pulled")
    ok(!run(pull, 2, song, { x: 40, y: teeth, down: false }).held && !run(pull, 1, song).held, "and let go, also when the pointer leaves")
    for (const t of [0.001, 0.05, 0.3]) { let z = s; for (let i = 0; i < 600; i++) z = K.step(z, { beat: i % 20 ? 1 : 0, low: 1, loud: 1 }, { x: Math.sin(i) * 900, y: Math.cos(i * 0.7) * 700, down: i % 50 > 40, was: i % 50 > 41, on: true }, m, t, false); ok(JSON.stringify(z).indexOf("null") < 0 && Math.abs(z.x) < 2 && Math.abs(z.nod) < 1, "steady at frames of " + t + " s") }
    const still = K.turned({ x: 10, y: 20, z: 0 }, { pitch: 0, yaw: 0, roll: 0 })
    ok(near(still.x, 10) && near(still.y, 20), "a point that does not turn")
    let least = 99, muddy = 0
    for (let h = 0; h < 36; h++) for (const [sb, sc] of [[1, 0.6], [0.6, 0], [0, 0]]) for (const far of [0, 0.08, 0.33, 0.5]) {
        const ink = (hue, sat) => ({ h: hue % 1, s: sat, l: 0.58 }), c = K.colours(ink(h / 36, 0.8), ink(h / 36 + far, sb), ink(h / 36 + 0.6, sc), false)
        least = Math.min(least, K.contrast(c.ground, c.light)); if (Math.max(...c.ground) < 0.3) muddy++
        if (![...c.ground, ...c.bone, ...c.light].every(v => v >= 0 && v <= 1)) ok(false, "a colour out of range")
    }
    ok(least >= 2.95 && muddy === 0, "the light stands out from the ground with every wallpaper: " + least + " " + muddy)
    const grey = K.colours({ h: 0, s: 0, l: 0.6 }, { h: 0, s: 0, l: 0.6 }, { h: 0, s: 0, l: 0.6 }, false)
    ok(near(grey.ground[0], grey.ground[2]) && near(grey.light[0], grey.light[2]), "a grey wallpaper stays grey")
    const by = f => existsSync(join(root, "modules/visuals/skull", f))
    ok(["skull.png", "skull-relief.png", "jaw.png", "jaw-relief.png"].every(by) && /BodyParts3D.*CC BY 4\.0/.test(read("CREDITS.md")), "its drawings are there, and where they come from is said")
    // the drawings' sizes are written down in QML
    const size = f => { const b = readFileSync(join(root, "modules/visuals/skull", f)); return b.readUInt32BE(16) + " * unit, " + b.readUInt32BE(20) + " * unit" }
    ok(read("modules/visuals/SkullLook.qml").includes(size("skull.png")) && read("modules/visuals/SkullJaw.qml").includes(size("jaw.png")), "and as large as the look thinks")
}

// ── the real MilkDrop presets ──
{
    const M = load("modules/visuals/Milkdrop.js", "parse, folders, pool, search, following, read, write, OWN, COVER, isOwn, inks, hand")
    const all = M.parse("! Transition/x.milk\nDancer/Glow/A  &  B - Rings (Red).milk\nDancer/C - Two.milk\nFractal/D.milk\n../etc/x.milk\n/abs.milk\nreadme.txt\nloose.milk\n")
    ok(all.length === 4 && all[0].name === "A & B - Rings (Red)" && all[0].folder === "Dancer" && all[3].folder === "" && all[2].name === "Fractal D" && M.folders(all).join() === "Dancer,Fractal", "the list: " + JSON.stringify(all))
    ok(M.search(all, " red  RINGS").length === 1 && M.search(all, "glow").length === 1 && M.search(all, "").length === 4 && M.search(all, "nothing").length === 0, "every word, in any order")
    const fav = { "Fractal/D.milk": true }
    ok(M.pool(all, "", fav).length === 4 && M.pool(all, "*", fav)[0].name === "Fractal D" && M.pool(all, "Dancer", fav).length === 2, "favourites and folders")
    ok(M.following(all, "Dancer/C - Two.milk", false, [], {}, 0) === "Fractal/D.milk" && M.following(all, "loose.milk", false, [], {}, 0) === all[0].path && M.following(all, "gone.milk", false, [], {}, 0) === all[0].path, "in order, round the end")
    ok(M.following(all, all[0].path, false, [], { [all[1].path]: true }, 0) === all[2].path && M.following([], "", true, [], {}, 0.5) === "", "a broken one is left out")
    let at = all[0].path, lately = [at], again = 0
    for (let i = 0; i < 200; i++) { const to = M.following(all, at, true, lately, {}, (i * 0.37) % 1); if (to === at) again++; at = to; lately.push(to) }
    ok(again === 0 && new Set(lately).size === 4 && M.following([all[0]], all[0].path, true, lately, {}, 0.9999) === all[0].path, "shuffled: never the same twice, and all come")
    const s = M.read(M.write({ favourites: fav, bad: {}, last: "x.milk", only: "*", shuffle: false }))
    ok(s.favourites["Fractal/D.milk"] && s.last === "x.milk" && s.only === "*" && s.shuffle === false && M.read("{") === null && M.read("[]") === null && M.read("{}").shuffle === true, "the file with the favourites")
    const mine = M.OWN.concat(all)
    ok(M.folders(mine)[0] === M.COVER && M.pool(mine, M.COVER, {}).length === 3 && M.isOwn(M.OWN[0].path) && !M.isOwn(all[0].path) && M.search(mine, "album art").length === 3, "the shell's own presets lead the list")
    for (const p of M.OWN) { const f = "tools/milkdrop/presets/" + p.path.slice(M.COVER.length + 1); ok(existsSync(join(root, f)) && read(f).includes("sampler sampler_cover;") && M.parse(p.path)[0].name === p.name, f + " is there and shows the cover") }
    ok(M.inks([{ r: 1, g: 0.5, b: 0 }, { r: 0, g: 0, b: 1 }, { r: 0.25, g: 0, b: 0 }]) === "1.000 0.500 0.000 0.000 0.000 1.000 0.250 0.000 0.000", "the wallpaper's inks, as the program reads them")
    ok(M.hand({ x: 10.4, y: 20.6, down: true }) === "hand 10 21 1" && M.hand({ x: 0, y: 5, down: 0 }) === "hand 0 5 0", "the pointer, as the program reads it")
    const c = read("tools/milkdrop/milkdrop.c"), sh = read("tools/milkdrop.sh")
    ok(["load", "cut", "open", "close", "show", "hide", "calm", "inks", "plain", "cover", "hand", "away"].every(w => c.includes(`"${w}"`)) && /presets are|list comes last/.test(sh) && !/\.milk"?$/m.test(read("CREDITS.md")), "the program knows its words")
}

// ── its files, its setting, its way in ──
for (const l of V.LOOKS) for (const f of l.grains ? ["visuals-storm.vert"] : l.item ? ["visuals-skull.frag", "visuals-skull-line.frag", "visuals-skull-bone.vert", "visuals-skull-bone.frag"] : [`visuals-${l.id}.frag`, ...(l.bend ? [`visuals-${l.id}-bend.frag`] : [])])
    ok(existsSync(join(root, "components/shaders", f)) && existsSync(join(root, "components/shaders", f + ".qsb")), f + " and its .qsb are there")
const block = s => s.match(/uniform buf \{([\s\S]*?)\};/)[1].replace(/\/\/.*$/gm, "").replace(/\s+/g, " ").trim()
ok(["visuals-storm.vert", "visuals-skull.glsl"].every(f => block(read("components/shaders/" + f)).startsWith(block(read("components/shaders/visuals.glsl")))), "every shader reads one block")
{
    const C = load("services/state/StateValidator.js", "checkKey, visuals, inkwell")
    ok(C.visuals.look.join() === [...ids, "milkdrop"].join(), "the setting takes the looks there are")
    ok(C.inkwell.look.join() === [...ids, "change"].join() && C.checkKey("layout", "show", "visuals", "inkwell.show") === "" && C.checkKey("layout", "show", "film", "inkwell.show").startsWith("ERR"), "the round cover takes the same looks")
    const good = { look: "nova", auto: false, every: 60, colours: "all", calm: true }, bad = { look: "bars", auto: "yes", every: 5, colours: "red", calm: 1 }
    for (const k of Object.keys(good)) ok(C.checkKey("layout", k, good[k], "visuals." + k) === "" && C.checkKey("layout", k, bad[k], "visuals." + k).startsWith("ERR"), "visuals." + k)
    ok(/visuals: \{ look: "tunnel", auto: true, every: 25, colours: "wallpaper", calm: false \}/.test(read("services/state/LayoutState.qml")), "defaults")
}
ok(/function visuals\(\): void \{ pen\.toggleVisuals\(\) \}/.test(read("shell.qml")) && /LazyLoader \{ active: VisualsState\.wanted; VisualsWindow/.test(read("modules/PenSurfaces.qml")), "its shortcut, and a window only while it is wanted")
ok(/icon: "visuals".*openVisuals\(\)/.test(read("modules/inkwell/InkwellLine.qml")) && /Qt\.Key_V: root\.openVisuals\(\)/.test(read("modules/inkwell/InkwellPlayer.qml")), "Inkwell's button and key")
{
    const I = load("modules/inkwell/Inkwell.js", "onScreen, place, layout, restRadius, openScale")
    for (const n of ["top-left", "top", "top-right", "bottom-left", "bottom", "bottom-right"]) {
        const s = I.place(n), l = I.layout(s, I.restRadius(150), 1, 1920, 1080), c = I.onScreen({ x: l.x, y: l.y, r: 50 }, s, l, 1920, 1080)
        ok(c.r === 50 && (s.middle ? near(c.x, 960) : s.right ? c.x > 1700 : c.x < 220) && (s.top ? c.y < 220 : c.y > 860), "it opens out of the cover: " + n + " " + JSON.stringify(c))
    }
}
ok(!/component [A-Z]\w*:/.test(readdirSync(join(root, "modules/visuals")).filter(f => f.endsWith(".qml")).map(f => read("modules/visuals/" + f)).join("\n")), "no inline components: a running shell can't reload them")
if (!failed) console.log("PASS visuals cases")

// ── offscreen smoke ──
const dir = mkdtempSync(join(tmpdir(), "visuals-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.visuals

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    property int left: 0
    FloatingWindow {
        implicitWidth: 1280; implicitHeight: 720; visible: true
        VisualsScreen { id: v; anchors.fill: parent; open: VisualsState.open; from: VisualsState.from; onCloseAsked: VisualsState.close(); onGone: { root.left++; VisualsState.gone() } }
    }
    // the picture's own logic, without a card
    VisualsStage { id: stage; width: 1280; height: 720 }
    property int at: 0
    Timer {
        interval: 400; running: true; repeat: true
        onTriggered: {
            const s = root.at++
            if (s === 0) {
                if (v.playing || v.stage.live || VisualsState.wanted || v.shown) return root.fail("closed, but it runs")
                VisualsState.openFrom("TEST-1", { x: 60, y: 660, r: 50 })
                stage.look = "tunnel"; stage.tick(0.02)
                if (stage.mix !== 1 || stage.second !== 0 || !stage.trails) return root.fail("the first look does not simply stand there")
                stage.look = "metal"
                if (stage.second !== 1 || stage.trails) return root.fail("the next look is not on top")
                stage.look = "skull"
                stage.pointer = { x: 1200, y: 200, down: true }
                for (let i = 0; i < 90; i++) { stage.heard = { bands: Array(12).fill(0.5), time: 20 + i / 60, beat: i % 30 / 60, usual: 0, low: 0.5, loud: 0.5 }; stage.passed = 1 / 60; stage.frames++ }
            } else if (s === 3) {
                if (v.grown !== 1 || v.cx !== 60 || !VisualsState.wanted) return root.fail("did not open: " + v.grown)
                if (v.canDraw || v.playing || v.stage.live || AudioService.spectrumUsers !== 0) return root.fail("it draws without a graphics card")
                if (!v.shown) return root.fail("no controls")
                v.choosing = true; v.choosing = false                    // the looks at the side, out and away
                v.move(1)
                if (VisualsState.look !== "silk") return root.fail("the arrow: " + VisualsState.look)
                v.pick("storm")
                ShellState.set("layout", "inkLevel", "off")
                if (VisualsState.look !== "tunnel") return root.fail("Grain storm without ink: " + VisualsState.look)
                ShellState.set("layout", "inkLevel", "full")
                if (VisualsState.look !== "storm") return root.fail("the choice was lost")
                if (ShellState.set("layout", "visuals.look", "bars") === "") return root.fail("a wrong look was accepted")
                VisualsState.toggle("OTHER")
                if (VisualsState.open || !VisualsState.wanted) return root.fail("asked for again, it closes first")
            } else if (s === 6) {
                if (VisualsState.wanted || root.left !== 1 || v.grown !== 0) return root.fail("closed, but it is still there: " + root.left + " " + v.grown)
                console.log("CHECK_OK visuals")
                Qt.quit()
            }
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "software", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 30000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop)|ERROR|WARN scene:|qml:.*(Error|undefined)/i.test(l))
    if (!(out.includes("CHECK_OK visuals") && !out.includes("CHECK_FAIL") && bad.length === 0)) { failed++; console.log("FAIL visuals smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS visuals smoke")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
