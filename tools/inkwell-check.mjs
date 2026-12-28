#!/usr/bin/env node
// inkwell-check — Inkwell, the music player (modules/inkwell/): Inkwell.js cases, the layout.inkwell schema, the move from
// the old music dial's settings, then an offscreen smoke test that mounts InkwellPlayer in a FloatingWindow (PanelWindow
// has no backend offscreen, so InkwellWindow is only parse-checked), opens and closes it, follows its settings and
// checks the services it holds. Offscreen has no GPU, so nothing animates there;
// the ink's timing is stepped by hand on a second InkwellTurn.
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
    const I = load("modules/inkwell/Inkwell.js", "MARGIN, LINE, place, places, closedKind, restRadius, openScale, layout, rowY, rowX, rowClear, rowBig, rowAt, ringFraction, scrubStep, SPIN, TURN, swept, spinNext, turnedTo, upright, noMarks, turnedBack, stirred, turns, reach, slice16, fmt, count, capital, albumKey, missingAlbums, releaseTag, firstSentence, lineAt, nextSleep, sleepSteps")
    for (const n of I.places) ok(I.place(n).name === n, "place " + n)
    ok(I.place("bottom-right").right && !I.place("bottom-right").top && !I.place("bottom-right").middle, "bottom right")
    ok(I.place("top").top && I.place("top").middle && !I.place("top").left && !I.place("top").right, "the middle of the top edge")
    ok(I.place(undefined).name === "bottom-left" && I.place("nope").name === "bottom-left", "an unknown place falls back")
    ok(I.closedKind("drop") === "drop" && I.closedKind("x") === "well", "closed kinds")
    ok(near(I.restRadius(undefined), 50) && near(I.restRadius(9999), 260 / 3) && near(I.restRadius(1), 30) && I.openScale(undefined) === 1 && near(I.openScale(9999), 520 / 480) && near(I.openScale(1), 0.75), "sizes keep their limits")
    for (const n of I.places) for (const [sw, sh] of [[1920, 1080], [1366, 768], [700, 1080]]) for (const size of [90, 150, 260]) for (const open of [360, 480, 520]) {
        const s = I.place(n), r = I.restRadius(size), l = I.layout(s, r, I.openScale(open), sw, sh), tag = [n, sw, sh, size, open].join(" "), b = l.box
        ok(Object.values(l).every(v => typeof v === "object" || Number.isFinite(v)), "layout has a number everywhere: " + tag)
        ok(l.w <= sw && l.h <= sh && l.x - r >= 0 && l.x + r <= l.w && l.y - r >= 0 && l.y + r <= l.h, "the small cover fits: " + tag)
        ok(l.x + l.hand * (r + l.lw) >= 0 && l.x + l.hand * (r + l.lw) <= l.w && l.lw >= 160, "the slim line fits: " + tag)
        ok(b.x >= 0 && b.y >= 0 && b.x + b.w <= l.w && b.y + b.h <= l.h && l.ox - l.R >= b.x && l.ox + l.R <= b.x + b.w && l.oy - l.R >= b.y && l.oy + l.R <= b.y + b.h, "the lists fit: " + tag)
        ok(s.middle ? near(l.x, l.w / 2) : near(s.right ? l.w - l.x : l.x, I.MARGIN + r), "the small cover lies in its corner: " + tag)
        ok((l.hand < 0) === s.right, "line and lists open away from the screen's edge: " + tag)
    }
    ok(I.rowY(0) === 0 && I.rowY(1) === 62 && I.rowY(-3) === -158 && [-4, -2, -1, 0, 1, 2, 4].every(d => I.rowAt(I.rowY(d)) === d), "rowY and rowAt")
    ok(I.rowX(0, 138) === 138 && I.rowX(100, 138) < 138 && I.rowX(9999, 138) === 0 && I.rowClear(0) === 1 && I.rowClear(4) === 0 && I.rowBig(0) === 1 && I.rowBig(1) === 0, "rows follow the circle and fade out")
    ok(near(I.ringFraction(0, -1), 0) && near(I.ringFraction(1, 0), 0.25) && near(I.ringFraction(0, 1), 0.5) && near(I.ringFraction(-1, 0), 0.75), "ringFraction runs clockwise from the top")
    ok(Object.values(I.turns).every(t => t.du > 0 && t.win[0] < t.win[1] && t.win[2] < t.win[3] && t.win[3] === 1), "the turns begin and end")
    ok(I.reach(0, 0, 30, 40) === 50 && I.reach(15, 20, 30, 40) === 25, "reach")
    ok(I.scrubStep(0.4, 0.45) === 0.45 && I.scrubStep(0.95, 0.03) === 1 && I.scrubStep(0.04, 0.97) === 0 && I.scrubStep(NaN, 0.2) === 0.2, "a drag holds at the ends")
    ok(near(I.swept(0, -1, 1, 0), 90) && near(I.swept(1, 0, 0, -1), -90) && near(I.swept(-1, 0.01, -1, -0.01), 2 * Math.atan(0.01) * 180 / Math.PI), "a hand going clockwise turns the record clockwise, across the left side too")
    let v = 0, secs = 0
    while (v !== I.SPIN && secs < 10) { v = I.spinNext(v, I.SPIN, 1 / 30); secs += 1 / 30 }
    ok(v === I.SPIN && secs < 3, "the record comes up to speed")
    while (v !== 0 && secs < 20) { v = I.spinNext(v, 0, 1 / 30); secs += 1 / 30 }
    ok(v === 0 && secs < 6, "and stops, so its frames end")
    ok(I.turnedTo(60, 360, 200) === 60 + I.TURN && I.turnedTo(60, -180, 200) === 60 - I.TURN / 2 && I.turnedTo(5, -720, 200) === 0 && I.turnedTo(190, 720, 200) === 200, "a turn by hand stays inside the song")
    ok(I.upright(350) === -10 && I.upright(-350) === 10 && I.upright(180) === 180, "it comes upright the short way")
    let ms = I.noMarks()
    for (let i = 0; i <= 30; i++) ms = I.stirred(ms, [-0.9 + i * 0.06, 0], 1 / 60)
    ok(ms.length === 6 && near(ms[0][0], 0.9) && ms[0][2] > 0.4 && ms.filter(m => m[2] > 0).length >= 4 && ms.every(m => m[2] <= 1) && near(ms[0][3], 0), "a stroke leaves a trail of marks, the newest under the pointer: " + JSON.stringify(ms))
    secs = 0
    while (ms.some(m => m[2] > 0) && secs < 10) { ms = I.stirred(ms, null, 1 / 60); secs += 1 / 60 }
    ok(secs > 0.5 && secs < 2.5, "and the cover heals, so its frames end: " + secs)
    const back = I.turnedBack(0, 1, 90)
    ok(near(back[0], 1) && near(back[1], 0), "a place on the turned record")
    ok(I.slice16([1, 2], 0).length === 16 && I.slice16([1, 2], 0)[1] === 1, "spectrum")
    ok(I.fmt(0) === "0:00" && I.fmt(65.9) === "1:05" && I.fmt(3725) === "1:02:05" && I.fmt(NaN) === "0:00", "fmt")
    ok(I.count(1, "song", "songs") === "1 song" && I.count(NaN, "song", "songs") === "0 songs" && I.capital("spotify") === "Spotify", "count and capital")
    const miss = I.missingAlbums([{ title: "Still Water", year: "2024" }, { title: "Old", year: "2010" }, { title: "Driftglass", year: "2022" }], ["still-water!"], 1)
    ok(miss.length === 1 && miss[0].title === "Driftglass", "missingAlbums")
    ok(I.releaseTag({ type: "ep", year: "2022" }) === "EP, 2022" && I.releaseTag({}) === "Album", "releaseTag")
    ok(I.firstSentence("A band from a town by the sea. They split.") === "A band from a town by the sea." && I.firstSentence("Short") === "Short", "firstSentence")
    ok(I.lineAt([{ t: 2 }, { t: 6 }], 0) === -1 && I.lineAt([{ t: 2 }, { t: 6 }], 7) === 1 && I.lineAt([], 3) === -1, "lineAt")
    ok([0, 15, 30, 60, -1].every((v, i, a) => I.nextSleep(v) === a[(i + 1) % 5]), "the sleep timer's steps go round")
    const icons = new Set([...read("components/LineIcon.qml").matchAll(/^\s+(\w+): (?:\["|"|\[)/gm)].map(m => m[1]))
    for (const f of readdirSync(join(root, "modules/inkwell")).filter(f => f.endsWith(".qml"))) for (const [, n] of read("modules/inkwell/" + f).matchAll(/\bicon: "(\w+)"/g)) ok(icons.has(n), f + ": there is no icon " + n)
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
    ok(/inkwell: \{ enabled: false, place: "bottom-left", closed: "well", size: 150, openSize: 480, trigger: "click", cover: "sharp", show: "cover", look: "tunnel" \}/.test(read("services/state/LayoutState.qml")), "defaults")
    const dflt = { enabled: false, place: "bottom-left", closed: "well", size: 150, openSize: 480, trigger: "click", cover: "sharp", show: "cover", look: "tunnel" }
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
    ok(/item: player\.shown && !player\.open && player\.closed !== "hidden" \? player\.dialHit : null/.test(w) && /item: player\.want && !player\.open \? player\.lineHit : null/.test(w) && /item: player\.open \? player\.listHit : null/.test(w), "input only where something is drawn")
    ok(/player\.raised \? WlrLayer\.Top : WlrLayer\.Bottom/.test(w) && /exclusiveZone: 0/.test(w), "closed it lies under the windows")
    ok(/function inkwell\(\)/.test(read("shell.qml")) && /function reactor\(\): void \{ pen\.toggleInkwell\(\) \}/.test(read("shell.qml")), "its shortcut, and the dial's old one, open it")
    ok(/running: root\.animate && root\.shown && root\.lively/.test(p), "frames run only while something moves")
    ok(!/spectrum/i.test(p + read("modules/inkwell/InkwellMedia.qml")), "it needs no spectrum")
    for (const f of ["inkwell-turn.vert", "inkwell-turn.frag", "inkwell-disc.frag", "inkwell-dot.frag", "inkwell-stir.vert", "inkwell-stir.frag"]) ok(existsSync(join(root, "components/shaders", f + ".qsb")), f + ".qsb is missing")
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
    // what InkwellTurn asks of its player
    QtObject {
        id: stage
        property bool listed: false
        property QtObject platter: QtObject { property real angle: 0 }
        property QtObject spare: QtObject { property bool ready: false; property var texture: null }
        readonly property var face: art
        property QtObject art: QtObject { property var texture: null }
        readonly property var lay: iw.lay
        readonly property real width: 700
        readonly property real height: 400
        function coverRadius(large) { return large ? 100 : 40 }
    }
    Item { id: viewA }
    Item { id: viewB }
    property var ends: []
    InkwellTurn { id: ink; host: stage; restView: viewA; openView: viewB; onEnded: k => root.ends.push(k) }
    function run(sec) { for (let i = 0; i < sec * 60; i++) ink.step(1 / 60, false) }
    // the ink's timing, moved by hand
    function inkCase() {
        ink.begin("open"); root.run(1)
        if (!ink.view || !(ink.q > 0.6 && ink.q < 0.72)) return "opening keeps no time: " + ink.q
        root.run(1)
        if (ink.busy || ink.visible || root.ends.join() !== "open") return "opening does not end: " + root.ends
        ink.begin("close"); root.run(0.2); for (let i = 0; i < 30; i++) ink.step(1 / 60, true)
        if (ink.busy) return "turned round half-way it does not hurry"
        ink.begin("song"); root.run(1.6)
        if (!ink.early || !ink.busy) return "the eye does not wait for the next cover: " + ink.q
        root.run(3)
        if (ink.busy) return "a cover that never comes holds it for ever"
        stage.spare.ready = true; ink.begin("song"); root.run(2.3)
        if (ink.busy || root.ends.join() !== "open,close,song,song") return "a new song does not end: " + root.ends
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
                if (!iw.shown || Math.abs(iw.r - 50) > 0.01 || iw.open || iw.listed || iw.raised) return root.fail("closed: shown " + iw.shown + " radius " + iw.r)
                if (MprisService.users < 1) return root.fail("mpris not held")
                if (MpdService.users !== 0 || LyricsService.users !== 0 || AudioService.spectrumUsers !== 0) return root.fail("holds services while closed")
                if (iw.implicitWidth !== 762 || iw.implicitHeight !== 480) return root.fail("window size " + iw.implicitWidth + "x" + iw.implicitHeight)
                const m = root.inkCase(); if (m) return root.fail(m)
                root.grab("closed")
                iw.nudge(5); iw.skip(1); iw.toggleLike(); iw.cycleRepeat(); iw.toggleShuffle()    // no player: nothing to do, never a throw
                iw.show()
                if (!iw.want || iw.hov !== 1 || !iw.raised || iw.lineHit.width < 392) return root.fail("the slim line does not come out")
                InkwellState.toggle("TEST-1")
            } else if (s === 2) {
                if (!iw.open || !iw.listed || !iw.raised || iw.want || iw.hov !== 0 || Math.abs(iw.lay.R - 104) > 0.01) return root.fail("did not open: radius " + iw.lay.R + " lists " + iw.listed)
                if (MpdService.users < 1) return root.fail("mpd not held while open")
                if (iw.list.items.length !== 0 || iw.list.emptyText !== "Nothing is playing. Start something in any music app.") return root.fail("nothing plays, and the wheel does not say so")
                root.grab("open")
                iw.setTab("lyrics")
            } else if (s === 3) {
                if (LyricsService.users !== 1) return root.fail("lyrics not held on their list: " + LyricsService.users)
                const x = iw.lay.ox
                ShellState.set("layout", "inkwell.place", "top-right")
                if (!iw.flip || iw.hand !== -1 || !(iw.lay.ox > x) || iw.lay.y > iw.height / 2 || iw.listHit.x + iw.listHit.width > iw.width) return root.fail("top right not followed")
                ShellState.set("layout", "inkwell.openSize", 360)
                if (Math.abs(iw.lay.R - 78) > 0.01) return root.fail("open size not followed: " + iw.lay.R)
            } else if (s === 4) {
                root.grab("open-right")
                InkwellState.toggle("OTHER")                    // asked for on another screen: this one closes
                if (iw.open || iw.listed) return root.fail("another screen's opening leaves this one open")
            } else if (s === 5) {
                if (MpdService.users !== 0 || LyricsService.users !== 0) return root.fail("services still held: " + MpdService.users + " / " + LyricsService.users)
                InkwellState.close()
                ShellState.set("layout", "inkwell.closed", "hidden")
                if (iw.shown) return root.fail("closed to nothing still shows")
                ShellState.set("layout", "inkwell.closed", "drop")
                if (!iw.shown || iw.r !== 15) return root.fail("drop: " + iw.r)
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
            } else if (s === 13) {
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
