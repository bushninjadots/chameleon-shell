#!/usr/bin/env node
// inkline-check — Inkline, the ink line along the bar (modules/inkline/): Inkline.js cases, the layout.inkline schema, the
// wiring in the bar, its panels, the search and the settings, then an offscreen smoke test that mounts InklineLayer over a
// stand-in bar and checks where the line runs, the words, the levels, the search's dock and the services it holds.
// Offscreen has no GPU, so this runs the plain drawing.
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
const eq = (a, b, msg) => ok(JSON.stringify(a) === JSON.stringify(b), msg + ": " + JSON.stringify(a))
const read = p => readFileSync(join(root, p), "utf8")
const load = (p, names) => {
    const o = {}
    vm.runInNewContext(read(p).replace(/^\.(pragma|import).*$/gm, "") + `\n;Object.assign(o, { ${names} })`, { o, console })
    return o
}

// ── pure helpers ──
{
    const I = load("modules/inkline/Inkline.js", "edge, fit, total, yAt, pack, follow, words, isLevel, pictureOf, pictures, MAX_PIECES, searchWidth, covers")
    eq(I.edge(10, 110, 40, 1), [[10, 40, 110, 40]], "a plain edge is one piece")
    const bay = I.edge(0, 1000, 40, 1, [{ cx: 500, w: 200, slope: 20, depth: 16 }])
    eq(bay, [[0, 40, 400, 40], [400, 40, 420, 56], [420, 56, 580, 56], [580, 56, 600, 40], [600, 40, 1000, 40]], "a bay is followed down and up")
    ok(I.edge(0, 1000, 40, -1, [{ cx: 500, w: 200, slope: 20, depth: 16 }])[2][1] === 24, "on a bottom bar a bay goes up")
    eq(I.edge(0, 100, 5, 1, [], [{ a: 40, b: 60 }]), [[0, 5, 40, 5], [60, 5, 100, 5]], "a cut-out is left open")
    ok(I.total(bay) > 1000 && I.total([]) === 0, "length")
    ok(I.yAt(bay, 500, 0) === 56 && I.yAt(bay, 410, 0) === 48 && I.yAt([], 5, 7) === 7, "height at a point")
    const many = Array.from({ length: 15 }, (_, i) => [i * 10, 0, i * 10 + (i === 3 ? 1 : 9), 0])
    ok(I.fit(many).length === I.MAX_PIECES && !I.fit(many).some(p => p[2] - p[0] === 1), "too many pieces: the shortest go")
    eq(I.pack([[1, 2, 3, 4], [5, 6, 7, 8]], 0), [1, 5, 0, 0, 2, 6, 0, 0, 3, 7, 0, 0, 4, 8, 0, 0], "pieces are the matrix's columns")
    const f = I.follow([], [1, 2, NaN], 1 / 30)
    ok(f.length === 32 && f[0] > 0.5 && f[1] <= 1 && f[2] === 0, "the sound follows, and stays in range")
    const T = { volume: "Volume", muted: "Muted", brightness: "Brightness", charging: "Charging" }
    eq(I.words({ kind: "volume", value: 0.625 }, T), { kind: "volume", head: "Volume", text: "63%", fault: false }, "volume")
    ok(I.words({ kind: "volume", value: 0.6, muted: true }, T).head === "Muted" && I.words({ kind: "" }, T) === null && I.words({ kind: "record" }, T) === null, "muted, and nothing to say")
    eq(I.words({ kind: "notify", title: "Ana", body: "Come\n  now", urgency: "critical" }, T), { kind: "notify", head: "Ana", text: "Come now", fault: true }, "a message becomes one plain line")
    ok(I.words({ kind: "notify", title: "Build <main> failed" }, T).head === "Build <main> failed", "angle brackets are text")
    ok(I.words({ kind: "notify", app: "Signal" }, T).head === "Signal" && I.isLevel("brightness") && !I.isLevel("notify"), "a message with no title")
    ok(I.pictureOf("notifications") === "bell" && I.pictureOf("herdr") === "" && I.pictureOf("toString") === "", "pictures")
    const rooms = read("modules/bar/InklineMount.qml").match(/pages: \[([^\]]+)\]/)[1].replace(/["\s]/g, "").split(",").sort()
    eq(rooms, Object.keys(I.pictures).sort(), "a page keeps room exactly when it has a picture")
    const art = read("modules/inkline/InklineArt.js")
    for (const k of Object.values(I.pictures)) ok(k === "player" || art.includes(`"${k}"`) || new RegExp("\\b" + k + "\\b").test(art), "drawn: " + k)
    const shallow = I.edge(0, 1920, 33, 1, [{ cx: 960, w: 192, slope: 8, depth: 8 }])
    ok(I.covers(shallow, 33, 420, 1500, 11), "the search joins a bar whose shallow bay it covers")
    ok(!I.covers(shallow, 33, 960, 1500, 11) && !I.covers(bay, 40, 0, 1000, 11), "not when the bay sticks out of it or is deep")
    ok(I.searchWidth(1920) === 1080 && I.searchWidth(600) < 600, "the search's width")
    if (!failed) console.log("PASS inkline helpers")
}

// ── layout.inkline ──
{
    const V = load("services/state/StateValidator.js", "checkKey")
    const good = { enabled: true, show: false, line: "day", sound: false, pictures: false, news: false, search: "own" }
    const bad = { enabled: "yes", show: "no", line: "week", sound: 1, pictures: "no", news: 3, search: "inkform" }
    for (const k of Object.keys(good)) {
        ok(V.checkKey("layout", k, good[k], "inkline." + k) === "", "accepts inkline." + k + " " + good[k])
        ok(V.checkKey("layout", k, bad[k], "inkline." + k).startsWith("ERR"), "rejects inkline." + k + " " + bad[k])
    }
    ok(/inkline: \{ enabled: false, show: true, line: "song", sound: true, pictures: true, news: true, search: "bar" \}/.test(read("services/state/LayoutState.qml")), "off by default")
    ok(/LAYOUT_PREFS = [^\]]*"inkline"/.test(read("services/state/PresetApply.js")), "a look leaves it alone")
    if (!failed) console.log("PASS inkline settings")
}

// ── wiring ──
let noQmlformat = false
{
    const files = readdirSync(join(root, "modules/inkline")).filter(f => f.endsWith(".qml")).map(f => "modules/inkline/" + f)
        .concat(["modules/bar/InklineMount.qml", "modules/bar/PowerModule.qml", "modules/island/PowerBody.qml", "modules/island/NotificationsBody.qml", "modules/customizer/InklineCard.qml"])
    for (const f of files) {
        const r = spawnSync("/usr/lib/qt6/bin/qmlformat", [join(root, f)], { encoding: "utf8" })
        if (r.error?.code === "ENOENT") { noQmlformat = true; break }
        ok(r.status === 0, f + " parse: " + (r.stderr || "").slice(0, 300))
    }
    ok(!/FrameAnimation/.test(files.map(read).join("\n")), "nothing in it runs every frame")
    ok(/visible: barTab\.classicBar/.test(read("modules/customizer/BarDecalsTab.qml")) && /"bar\/ink": "bar\/style#Ink line and pictures"/.test(read("modules/customizer/SettingsNav.js")), "its settings page")
    ok(/dock: win\.dock/.test(read("modules/launcher/InkformLauncherWindow.qml")), "the Inkform search takes its place from the bar")
    const layer = read("modules/inkline/InklineLayer.qml")
    ok((layer.match(/HoverHandler \{/g) || []).length === 1 && /HoverHandler \{ id: hover; parent: host\.bar\.contentItem/.test(layer), "its hover handler lies over the bar: nothing under it would feel the pointer")
    ok(/canWrite: host\.awake && !host\.filled/.test(layer), "behind a full-screen window it keeps the news to itself")
    for (const f of ["modules/inkline/InklinePictureArea.qml", "modules/inkwell/InkwellPlayer.qml"]) ok(!/muted[^\n]*\) AudioService\.toggleMute\(\)/.test(read(f)), f + ": a drag can flip the sound off again")
    ok(/if \(!rib\.inked\) for[\s\S]*if \(!rib\.inked\) for/.test(read("modules/bar/DayRibbon.qml")), "the day ribbon's rail lies under the ink")
    ok(/id: filling[\s\S]*onFinished:/.test(read("modules/island/PowerBody.qml")) && /onPressed: root\.hold/.test(read("modules/island/PowerBody.qml")), "leaving needs a hold")
    for (const s of ["inkline-line.vert", "inkline-pour.vert", "inkline-hop.vert"]) ok(existsSync(join(root, "components/shaders", s + ".qsb")), s + ".qsb is missing")
    if (!failed) console.log("PASS inkline wiring")
}

// ── offscreen smoke ──
const dir = mkdtempSync(join(tmpdir(), "inkline-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.bar
import qs.modules.inkline

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: 1200; implicitHeight: 300; visible: true
        color: "transparent"
        Item {   // what the layer reads from DynamicBar
            id: bar
            anchors.fill: parent
            property string barId: "top"
            property string edge: "top"
            property bool isBottom: false
            property bool activeBar: true
            property bool isRuler: false
            property real revealFrac: 1
            property real barH: 34
            property string shape: "full"
            property real notchDepth: 0
            property real screenOriginY: 0
            property string outputName: "TEST-1"
            property bool pillMode: false
            property Item pillHost: null
            property bool prismCenter: false
            property bool isCutout: false
            property var notchList: []
            property var popouts: null
            property alias ink: mount
            property Item chassis: box
            function sectionItem(n) { return n === "left" ? l : n === "right" ? r : c }
            function collectSlots(s, out) {}
            Item { id: box; x: 0; width: 1200; height: 34; property real effRadius: 10; property real effChamfer: 0; property var cutout: null; property real topDepth: 0
                Item { id: l; width: 200; height: 34 }
                Item { id: c; x: 550; width: 100; height: 34 }
                Item { id: r; x: 900; width: 300; height: 34 } }
            InklineMount { id: mount; bar: bar }
        }
    }
    readonly property var ink: mount.item
    InklineSheet { id: sheet; width: 600; height: 1000 }
    property int at: 0
    Timer {
        interval: 500; running: true; repeat: true
        onTriggered: {
            const s = root.at++
            if (s === 0) {
                if (mount.item || InklineState.writers || ActivityService.users || mount.room("time")) return root.fail("off, but it is there")
                ShellState.set("layout", "inkline.enabled", true)
            } else if (s === 1) {
                const i = root.ink
                if (!i) return root.fail("on, but it is not there")
                if (i.pieces.length !== 1 || i.pieces[0].join() !== "10,33,1190,33") return root.fail("the line: " + JSON.stringify(i.pieces))
                if (InklineState.writers !== 1 || ActivityService.users !== 1) return root.fail("does not take the news")
                if (mount.room("time") !== 154 || mount.room("herdr") !== 0) return root.fail("room for pictures")
                const d = InklineState.dockFor("TEST-1")
                if (!d || d.edge !== "top" || d.y !== 33 || !d.whole) return root.fail("the search has no dock: " + JSON.stringify(d))
                if (!InklineState.takeLevel("VOL", 0.4, false)) return root.fail("the volume window was not replaced")
                if (Math.abs(i.level - 0.4) > 1e-6) return root.fail("the line does not show the level: " + i.level)
            } else if (s === 2) {
                if (root.ink.dim !== 0) return root.fail("the middle does not make room for words")
                bar.notchList = [{ pos: 0.5, width: 260, depth: 24, slope: 24 }]
                if (root.ink.pieces.length !== 5) return root.fail("the bay is not followed: " + root.ink.pieces.length)
                const d = InklineState.dockFor("TEST-1")
                if (d.y !== 57 || d.whole) return root.fail("the search covers the bay: " + JSON.stringify(d))
                bar.notchList = [{ pos: 0, width: 600, depth: 24, slope: 24 }]
                if (Math.abs(root.ink.lowY - 33) > 0.1) return root.fail("a bay at the left end is drawn in the middle")
                bar.notchList = [{ pos: 0.5, width: 190, depth: 8, slope: 8 }]
                const sh = InklineState.dockFor("TEST-1")
                if (sh.y !== 33 || !sh.whole) return root.fail("the search does not join over a shallow bay: " + JSON.stringify(sh))
                InklineState.searchOn = "TEST-1"
                if (root.ink.opening.z !== 1) return root.fail("the line crosses the open search")
                bar.notchList = [{ pos: 0.5, width: 260, depth: 24, slope: 24 }]
                if (InklineState.dockFor("TEST-1").y !== 33) return root.fail("the open search jumps when the bay grows")
                InklineState.searchOn = ""
                if (InklineState.dockFor("TEST-1").y !== 57 || root.ink.opening.z !== 0) return root.fail("the dock stays behind after the search")
                bar.notchList = []
                sheet.dock = InklineState.dockFor("TEST-1")
                if (sheet.sheetX < 0 || sheet.sheetW > sheet.width) return root.fail("the search is wider than a narrow screen: " + sheet.sheetW)
                // hidden, the line is gone and everything else stays
                const drawn = root.ink.children[0]
                if (!drawn.visible || !mount.lined) return root.fail("the line is not drawn")
                ShellState.set("layout", "inkline.show", false)
                if (drawn.visible || mount.lined) return root.fail("the line is still drawn")
                if (MprisService.users || InklineState.writers !== 1 || mount.room("time") !== 154 || !InklineState.dockFor("TEST-1")) return root.fail("hiding the line took more with it")
                ShellState.set("layout", "inkline.show", true)
                if (!drawn.visible) return root.fail("the line does not come back")
                ShellState.set("layout", "inkline.search", "own")
                if (InklineState.dockFor("TEST-1") !== null) return root.fail("full screen search still hangs from the bar")
                ShellState.set("layout", "inkline.search", "bar")
            } else if (s === 6) {
                if (root.ink.level !== -1 || root.ink.dim !== 1) return root.fail("the volume stays up")
                bar.isCutout = true
                if (InklineState.writers !== 0 || ActivityService.users !== 0 || InklineState.takeLevel("VOL", 0.4, false)) return root.fail("no room for words, but it takes the news")
                bar.isCutout = false
                if (InklineState.writers !== 1) return root.fail("room again, but it stays silent")
                ShellState.set("layout", "inkline.enabled", false)
            } else if (s === 7) {
                if (mount.item || InklineState.writers || ActivityService.users || AudioService.spectrumUsers || MprisService.users) return root.fail("turned off, but still held: " + [InklineState.writers, ActivityService.users, AudioService.spectrumUsers, MprisService.users])
                if (Object.keys(InklineState.docks).length || mount.dim !== 1) return root.fail("turned off, but the dock stays")
                console.log("CHECK_OK inkline")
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
    const pass = out.includes("CHECK_OK inkline") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL inkline smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS inkline smoke")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
if (failed) process.exit(1)
if (noQmlformat) skip("parsing the QML files needs qmlformat (Qt 6 declarative tools), which is not installed; the other cases passed")
