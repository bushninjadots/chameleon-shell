#!/usr/bin/env node
// inkwell-check — Inkwell, the music player (modules/inkwell/): Inkwell.js cases, the layout.inkwell schema, the move from
// the old music dial's settings, then an offscreen smoke test that mounts InkwellPlayer in a FloatingWindow (PanelWindow
// has no backend offscreen, so InkwellWindow is only parse-checked), opens and closes it, follows its settings and
// checks the services it holds. Offscreen has no GPU: this runs the plain drawing (InkwellPlain); the ink's motion is
// stepped by hand on a second InkwellInk.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, readdirSync, existsSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { isNoDesktopWarning, skip } from "./check-env.mjs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }
const near = (a, b) => Math.abs(a - b) < 1e-6
const read = p => readFileSync(join(root, p), "utf8")
const load = (p, names) => {
    const o = {}
    vm.runInNewContext(read(p).replace(/^\.(pragma|import).*$/gm, "") + `\n;Object.assign(o, { ${names} })`, { o, console })
    return o
}

// ── pure helpers ──
{
    const I = load("modules/inkwell/Inkwell.js", "place, places, closedKind, openRadius, restRadius, cardFar, cardDeep, fitRadius, signAt, frontPath, backPath, glassPath, cardPath, marksPath, onBody, cutAt, below, along, tubeAt, KEYS, ringAngle, inCut, rowY, rowIn, rowScale, ringFraction, scrubStep, slice16, bass, energy, fmt, count, capital, albumKey, missingAlbums, releaseTag, firstSentence, lineAt, nextSleep, sleepSteps, signs")
    for (const n of I.places) ok(I.place(n).name === n, "place " + n)
    ok(I.place("bottom-right").right && !I.place("bottom-right").top && !I.place("bottom-right").middle, "bottom right")
    ok(I.place("top").top && I.place("top").middle && !I.place("top").left && !I.place("top").right, "the middle of the top edge")
    ok(I.place(undefined).name === "bottom-left" && I.place("nope").name === "bottom-left", "an unknown place falls back")
    ok(I.closedKind("drop") === "drop" && I.closedKind("x") === "well", "closed kinds")
    ok(near(I.openRadius(undefined), 148.8) && near(I.openRadius(9999), 161.2) && near(I.openRadius(1), 111.6) && near(I.restRadius(undefined), 65.25) && near(I.restRadius(20), 39.15), "sizes keep their limits")
    ok(near(I.cardFar(148.8, 1920), 5.37 * 148.8) && near(I.cardFar(111.6, 1920), 611.248) && near(I.cardFar(148.8, 800), 623.2), "the lists fit the screen")
    ok(near(I.fitRadius(148.8, 1920, 1080), 148.8) && 1.3 * I.fitRadius(161.2, 1366, 460) + 214 + 28 <= 460 && 6.37 * I.fitRadius(161.2, 700, 1080) + 28 <= 700.01, "a small screen gets a smaller dial")
    ok(I.cutAt(15) === 0 && I.cutAt(39.15) === 1 && I.below(0) === 1 && near(I.below(1), 2.77) && near(I.below(1, 1), 5.37), "a drop is a circle, the smallest player has the whole shape")
    const ways = [[1, 1], [1, -1], [-1, 1], [-1, -1]], all = f => ways.map(([h, v]) => I[f](1000, 300, 100, 1, h, v))
    ok((I.frontPath(500, 300, 15, 0, 1, 1).match(/A /g) || []).length === 2 && (I.glassPath(500, 300, 100, 0, 1, 1).match(/A /g) || []).length === 2, "a drop's outline")
    const long = f => ways.map(([h, v]) => I[f](1000, 300, 100, 1, h, v, 1))
    const svg = [...all("frontPath"), ...all("backPath"), ...long("frontPath"), ...long("backPath"), ...ways.map(([h, v]) => I.marksPath(1000, 300, 100, h, v, 1)), ...all("glassPath"), ...ways.map(([h, v]) => I.marksPath(1000, 300, 100, h, v)), ...[0.01, 0.4, 1].flatMap(e => ways.map(([h, v]) => I.cardPath(1000, 300, 100, 600, e, h, v)))]
    ok(svg.every(d => /^M /.test(d) && !/NaN|undefined|Infinity/.test(d)), "outlines are whole paths")
    ok(all("frontPath").map(d => d.includes("1277.00 ") ? 1 : d.includes("723.00 ") ? -1 : 0).join() === "1,1,-1,-1", "the body lies on its side, the small dial away from the screen's edge")
    ok(long("frontPath").map(d => d.includes("1537.00 ") ? 1 : d.includes("463.00 ") ? -1 : 0).join() === "1,1,-1,-1", "open, the neck draws out")
    ok(ways.every(([h, v]) => [[0, 0], [300, -22], [300, -40], [492, -22], [530, 10]].every(([x, y]) => I.onBody(h * x, v * y, 100, 1, h, v, 1)) && [[300, -60], [300, 20], [545, -22]].every(([x, y]) => !I.onBody(h * x, v * y, 100, 1, h, v, 1))), "and takes the pointer only where it is drawn")
    { const K = I.KEYS, T = I.tubeAt(1), half = K.step / 2                       // four choices, the time left, sound, its tube, back and next, the small dial
      ok(K.step * 111.6 >= 24 && K.first + 3 * K.step + half + 0.3 <= K.mute - half + 1e-9 && K.mute + half < T.top && T.bottom < K.last - K.step - half && K.last + half < I.along(1.86, 1), "the buttons fit the open neck in one line") }
    ok(ways.every(([h, v]) => { const d = I.cardPath(1000, 300, 100, 600, 1, h, v); return d.includes((1000 + h * 600).toFixed(2)) && d.includes((300 + v * 244).toFixed(2)) }), "the card reaches both its sides")
    ok(ways.every(([h, v]) => [[0, 0], [60, 60], [150, -60], [170, 30], [270, -22], [235, -60], [268, 20]].every(([x, y]) => I.onBody(h * x, v * y, 100, 1, h, v))), "the body takes the pointer")
    ok(ways.every(([h, v]) => [[120, 95], [150, -95], [260, 40], [270, -66], [290, 0], [-110, 0]].every(([x, y]) => !I.onBody(h * x, v * y, 100, 1, h, v))) && !I.onBody(60, 0, 15, 0, 1, 1), "beside the body the desktop does")
    ok(ways.every(([h, v]) => ["2:13", "#play", "64%"].every(n => { const [x, y] = I.signAt(n, h, v); return !I.inCut(x, y, h, v) && Math.hypot(x, y) < 0.5 })), "signs stand clear of the missing quarter")
    ok(I.rowY(0, 82, 55) === 0 && I.rowY(1, 82, 55) === 82 && I.rowY(-3, 82, 55) === -192, "rowY")
    ok(I.rowIn(0, 240) === 0 && I.rowIn(100, 240) < 0 && I.rowScale(0) === 1 && near(I.rowScale(2), 0.72), "rows follow the circle")
    ok(near(I.ringFraction(1, 0, 1, -1), 0) && near(I.ringFraction(0, 1, 1, -1), 1 / 3) && near(I.ringFraction(-1, 0, 1, -1), 2 / 3) && near(I.ringFraction(0, -1, 1, -1), 1), "ringFraction: at the bottom left it runs from 3 o'clock to 12")
    ok(near(I.ringFraction(0, 1, 1, 1), 0) && near(I.ringFraction(1, 0, 1, 1), 1) && near(I.ringFraction(-1, 0, -1, 1), 0) && near(I.ringFraction(0, 1, -1, 1), 1) && near(I.ringFraction(0, -1, -1, -1), 0) && near(I.ringFraction(-1, 0, -1, -1), 1), "ringFraction: the gap in the other corners")
    ok(I.ringFraction(0.3, -0.9, 1, -1) === 1 && I.ringFraction(0.9, -0.3, 1, -1) === 0 && I.inCut(1, -1, 1, -1) && !I.inCut(1, 1, 1, -1), "in the gap: the nearer end")
    ok([0, 0.2, 0.7, 1].every(f => ways.every(([h, v]) => near(I.ringFraction(Math.cos(I.ringAngle(f, h, v)), Math.sin(I.ringAngle(f, h, v)), h, v), f))), "ringAngle is ringFraction's other way")
    ok(I.scrubStep(0.4, 0.45) === 0.45 && I.scrubStep(0.95, 0.03) === 1 && I.scrubStep(0.04, 0.97) === 0 && I.scrubStep(NaN, 0.2) === 0.2, "a drag holds at the ends")
    ok(I.slice16([1, 2], 0).length === 16 && I.slice16([1, 2], 0)[1] === 1 && near(I.bass([0.3, 0.6, 0.9]), 0.6) && I.energy([]) === 0, "spectrum")
    ok(I.fmt(0) === "0:00" && I.fmt(65.9) === "1:05" && I.fmt(3725) === "1:02:05" && I.fmt(NaN) === "0:00", "fmt")
    ok(I.count(1, "song", "songs") === "1 song" && I.count(NaN, "song", "songs") === "0 songs" && I.capital("spotify") === "Spotify", "count and capital")
    const miss = I.missingAlbums([{ title: "Still Water", year: "2024" }, { title: "Old", year: "2010" }, { title: "Driftglass", year: "2022" }], ["still-water!"], 1)
    ok(miss.length === 1 && miss[0].title === "Driftglass", "missingAlbums")
    ok(I.releaseTag({ type: "ep", year: "2022" }) === "EP, 2022" && I.releaseTag({}) === "Album", "releaseTag")
    ok(I.firstSentence("A band from a town by the sea. They split.") === "A band from a town by the sea." && I.firstSentence("Short") === "Short", "firstSentence")
    ok(I.lineAt([{ t: 2 }, { t: 6 }], 0) === -1 && I.lineAt([{ t: 2 }, { t: 6 }], 7) === 1 && I.lineAt([], 3) === -1, "lineAt")
    ok([0, 15, 30, 60, -1].every((v, i, a) => I.nextSleep(v) === a[(i + 1) % 5]), "the sleep timer's steps go round")
    const used = new Set([...read("modules/inkwell/InkwellPlayer.qml").concat(read("modules/inkwell/InkwellInk.qml")).matchAll(/"(#[a-z]+)"/g)].map(m => m[1]))
    for (const s of used) ok(I.signs[s] && I.signs[s].d, "a sign is drawn for " + s)
    if (!failed) console.log("PASS inkwell helpers")
}

// ── layout.inkwell and the move from the dial ──
{
    const V = load("services/state/StateValidator.js", "checkKey"), H = load("services/state/StateHelpers.js", "normalizeLayout, migrateDial")
    const good = { enabled: true, place: "top", closed: "drop", size: 90, openSize: 520, trigger: "hover+click", cover: "theme" }
    const bad = { enabled: "yes", place: "left", closed: "gone", size: 89, openSize: "480", trigger: "hover", cover: "blurry" }
    for (const k of Object.keys(good)) {
        ok(V.checkKey("layout", k, good[k], "inkwell." + k) === "", "accepts inkwell." + k + " " + good[k])
        ok(V.checkKey("layout", k, bad[k], "inkwell." + k).startsWith("ERR"), "rejects inkwell." + k + " " + bad[k])
    }
    for (const k of ["toString", "hasOwnProperty"]) ok(V.checkKey("layout", k, 3, "inkwell." + k) === "", "an inherited name is just an unknown key: " + k)
    ok(/inkwell: \{ enabled: false, place: "bottom-left", closed: "well", size: 150, openSize: 480, trigger: "click", cover: "sharp" \}/.test(read("services/state/LayoutState.qml")), "defaults")
    const dflt = { enabled: false, place: "bottom-left", closed: "well", size: 150, openSize: 480, trigger: "click", cover: "sharp" }
    const move = r => { const l = { dnd: true, inkwell: { ...dflt }, ...r }; const changed = H.normalizeLayout(l); return { l, changed } }
    let m = move({ reactor: { enabled: true, corner: "top-right", size: 300, dial: "vinyl", trigger: "hover+click", sections: ["vis"], barLength: 900 } })
    ok(m.changed && !m.l.reactor && m.l.dnd === true, "the dial's settings go, the rest of the file stays")
    ok(JSON.stringify(m.l.inkwell) === JSON.stringify({ ...dflt, enabled: true, place: "top-right", size: 260, trigger: "hover+click" }), "a dial that was on becomes an Inkwell that is on, in the same corner: " + JSON.stringify(m.l.inkwell))
    m = move({ reactor: { enabled: false, corner: "bottom-right" } })
    ok(m.l.inkwell.enabled === false && m.l.inkwell.place === "bottom-right", "a dial that was off stays off")
    m = move({ reactor: { enabled: true }, lookReactor: { set: { enabled: true, corner: "bottom-left", size: 150 }, was: { enabled: false, corner: "top-left", dial: "hud" } } })
    ok(!m.l.lookReactor && m.l.lookInkwell.set.place === "bottom-left" && m.l.lookInkwell.was.enabled === false && !("dial" in m.l.lookInkwell.was), "what a look changed moves too")
    ok(!move({}).changed && !move({ reactor: null }).l.reactor, "nothing to move, or a broken value")
    if (!failed) console.log("PASS inkwell settings")
}

// ── the dial is gone; the window's wiring ──
let noQmlformat = false
{
    ok(!existsSync(join(root, "modules/reactor")) && !existsSync(join(root, "components/shaders/reactor-flow.frag")), "the music dial's files are gone")
    for (const f of readdirSync(join(root, "modules/inkwell")).filter(f => f.endsWith(".qml"))) {
        const r = spawnSync("/usr/lib/qt6/bin/qmlformat", [join(root, "modules/inkwell", f)], { encoding: "utf8" })
        if (r.error?.code === "ENOENT") { noQmlformat = true; break }
        ok(r.status === 0, f + " parse: " + (r.stderr || "").slice(0, 300))
    }
    const w = read("modules/inkwell/InkwellWindow.qml"), p = read("modules/inkwell/InkwellPlayer.qml")
    ok(/item: player\.shown \? player\.dialHit : null/.test(w) && /player\.neckHit : null/.test(w) && /player\.footHit : null/.test(w) && /player\.panelHit\.visible \? player\.panelHit : null/.test(w), "input only where something is drawn")
    ok(/player\.raised \? WlrLayer\.Top : WlrLayer\.Bottom/.test(w) && /exclusiveZone: 0/.test(w), "closed it lies under the windows")
    ok(/function inkwell\(\)/.test(read("shell.qml")) && /function reactor\(\): void \{ pen\.toggleInkwell\(\) \}/.test(read("shell.qml")), "its shortcut, and the dial's old one, open it")
    ok(/running: root\.animate && root\.shown && \(!root\.sprung \|\| root\.lively \|\| root\.opening && MprisService\.playing\)/.test(p), "frames run only while something moves")
    for (const s of ["inkwell-grains.vert", "inkwell-ring.vert", "inkwell-cover.frag", "inkwell-dot.frag"]) ok(existsSync(join(root, "components/shaders", s + ".qsb")), s + ".qsb is missing")
    if (!failed) console.log("PASS inkwell wiring")
}

// ── offscreen smoke ──
const dir = mkdtempSync(join(tmpdir(), "inkwell-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.inkwell

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: iw.implicitWidth; implicitHeight: iw.implicitHeight; visible: true
        color: "transparent"
        InkwellPlayer { id: iw; anchors.fill: parent; screenName: "TEST-1" }
    }
    QtObject { id: stage; property bool animate: true }
    InkwellInk { id: ink; host: stage }
    function run(sec) { for (let i = 0; i < sec * 60; i++) ink.step(1 / 60) }
    // the ink itself, moved by hand
    function inkCase() {
        ink.rest = "cover"; root.run(4)
        if (ink.settle !== 1 || ink.busy) return "a cover that lies still does not settle: " + ink.settle + " busy " + ink.busy
        ink.rest = "paused"; root.run(0.1)
        if (!(ink.wPool > 0.02 && ink.wPool < 0.98)) return "pausing jumps: " + ink.wPool
        ink.rest = "cover"; root.run(4)
        if (ink.wCover !== 1 || ink.wPool !== 0 || ink.settle !== 1) return "turned round half-way it does not come back"
        ink.rest = "paused"; root.run(5)
        if (ink.wPool !== 1 || ink.signK !== 1 || ink.sign !== "#play" || ink.busy) return "paused does not come to rest: pool " + ink.wPool + " sign " + ink.sign + " busy " + ink.busy
        ink.rest = "cover"; root.run(4)
        ink.show("1:23", "wall", 0); root.run(1)
        if (ink.wWall < 0.99 || ink.settle !== 0) return "a sign does not clear the well"
        ink.release(0); root.run(4)
        ink.nextArt = "file:///nowhere/a.png"; ink.pourTo(1); root.run(0.3)
        if (!(ink.pour > 0.3)) return "a new song does not pour"
        root.run(4)
        if (ink.pour !== 0 || String(ink.shownArt) !== "file:///nowhere/a.png" || ink.busy) return "the new cover did not come in"
        stage.animate = false
        ink.rest = "paused"
        if (ink.wPool !== 1 || ink.wCover !== 0) return "reduced motion: pausing does not land at once"
        ink.rest = "cover"
        if (ink.wCover !== 1 || ink.settle !== 1 || ink.signK !== 0) return "reduced motion: playing does not land at once"
        return ""
    }
    property int at: 0
    readonly property string shot: Quickshell.env("INKWELL_SHOT") || ""
    function grab(tag) { if (root.shot) iw.grabToImage(r => r.saveToFile(root.shot + "-" + tag + ".png")) }
    Timer {
        interval: 500; running: true; repeat: true
        onTriggered: {
            const s = root.at++
            if (s === 0) {
                if (iw.shown || InkwellState.wanted) return root.fail("off, but it shows")
                ShellState.set("layout", "inkwell.enabled", true)
            } else if (s === 1) {
                if (!iw.shown || Math.abs(iw.rc - 65.25) > 0.01 || iw.open || iw.raised) return root.fail("closed: shown " + iw.shown + " radius " + iw.rc)
                if (MprisService.users < 1) return root.fail("mpris not held")
                if (MpdService.users !== 0 || LyricsService.users !== 0 || AudioService.spectrumUsers !== 0) return root.fail("holds services while closed")
                if (iw.implicitWidth !== 976 || iw.implicitHeight !== 436) return root.fail("window size " + iw.implicitWidth + "x" + iw.implicitHeight)
                const m = root.inkCase(); if (m) return root.fail(m)
                root.grab("closed")
                iw.nudge(5); iw.skip(1); iw.toggleLike(); iw.cycleRepeat(); iw.toggleShuffle()    // no player: nothing to do, never a throw
                InkwellState.toggle("TEST-1")
            } else if (s === 2) {
                if (!iw.open || Math.abs(iw.rc - 148.8) > 0.01 || iw.wide !== 1 || !iw.raised || !iw.panelHit.visible) return root.fail("did not open: radius " + iw.rc + " lists " + iw.wide)
                if (MpdService.users < 1) return root.fail("mpd not held while open")
                if (iw.list.items.length !== 0 || iw.list.emptyText !== "Nothing is playing. Start something in any music app.") return root.fail("nothing plays, and the wheel does not say so")
                if (!(iw.hit.x >= 0 && iw.hit.y >= 0 && iw.hit.x + iw.hit.width <= iw.width)) return root.fail("the well leaves the window")
                root.grab("open")
                iw.setTab("lyrics")
            } else if (s === 3) {
                if (LyricsService.users !== 1) return root.fail("lyrics not held on their list: " + LyricsService.users)
                const x = iw.cx
                ShellState.set("layout", "inkwell.place", "top-right")
                if (!iw.flip || !(iw.cx > x) || iw.panelX < 0 || iw.cy > iw.height / 2 + 1 || iw.panelHit.x + iw.panelHit.width > iw.cx || iw.panelHit.y < iw.cy) return root.fail("top right not followed")
                ShellState.set("layout", "inkwell.openSize", 400)
                if (Math.abs(iw.rc - 124) > 0.01) return root.fail("open size not followed: " + iw.rc)
            } else if (s === 4) {
                root.grab("open-right")
                InkwellState.toggle("OTHER")                    // asked for on another screen: this one closes
                if (iw.open || iw.panelHit.visible) return root.fail("another screen's opening leaves this one open")
            } else if (s === 5) {
                if (MpdService.users !== 0 || LyricsService.users !== 0) return root.fail("services still held: " + MpdService.users + " / " + LyricsService.users)
                InkwellState.close()
                ShellState.set("layout", "inkwell.closed", "hidden")
                if (iw.shown) return root.fail("closed to nothing still shows")
                ShellState.set("layout", "inkwell.closed", "drop")
                if (!iw.shown || iw.rc !== 15) return root.fail("drop: " + iw.rc)
                if (ShellState.set("layout", "inkwell.place", "nowhere") === "") return root.fail("a wrong place was accepted")
                ShellState.set("layout", "inkwell.enabled", false)
                InkwellState.toggle("TEST-1")
            } else if (s === 6) {
                if (!iw.open || !InkwellState.wanted) return root.fail("the shortcut does not open it while it is off")
                InkwellState.setSleep(15)
                if (!InkwellState.sleeping || !(InkwellState.sleepLeft > 890)) return root.fail("sleep timer: " + InkwellState.sleepLeft)
                InkwellState.setSleep(-1)
                if (InkwellState.sleeping) return root.fail("the end of a song, with no song")
                InkwellState.close()
            } else if (s === 10) {
                if (iw.shown || InkwellState.wanted) return root.fail("off and closed, but the window stays")
                console.log("CHECK_OK inkwell")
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
    const pass = out.includes("CHECK_OK inkwell") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL inkwell smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS inkwell smoke")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
if (failed) process.exit(1)
if (noQmlformat) skip("parsing the QML files needs qmlformat (Qt 6 declarative tools), which is not installed; the other cases passed")
