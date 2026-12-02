#!/usr/bin/env node
// control-center-check — unit tests for modules/bento/ControlCenterLayout.js + isolated offscreen
// Quickshell checks for services/ControlCenterService.qml (notes, layout persistence, mock picker).
// Run: node tools/control-center-check.mjs
import assert from "node:assert/strict"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawn, spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const layoutJsPath = join(root, "modules/bento/ControlCenterLayout.js")
assert.ok(existsSync(layoutJsPath), "missing modules/bento/ControlCenterLayout.js")

const layoutSrc = readFileSync(layoutJsPath, "utf8")
const L = {}
vm.runInNewContext(
    layoutSrc.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(L, { ALL_CARDS, DEFAULT_BAYS, CARD_META, normalizeLayout, moveCard, moveCardByDelta, hideCard, showCard, findCardBay, clampSlabWidth, monthGrid, sortNotes, normalizeProfile, profileMetrics, visibleCards, realIndex, clampProfile, spanAfterDrag })",
    { L, Array, Date, Math, Number, Object, String }
)

let passed = 0
function check(name, fn) {
    fn()
    passed++
    console.log("PASS " + name)
}

check("normalizeLayout-defaults-and-corrupt-input", () => {
    const def = L.normalizeLayout(null, null)
    assert.deepEqual(JSON.parse(JSON.stringify(def)), {
        bays: [["profile", "calendar"], ["media", "notes"], ["controls", "telemetry"]],
        hidden: []
    })
    const dup = L.normalizeLayout(
        [["profile", "profile", "bogus"], ["media"], [], ["notes"]],
        ["calendar", "calendar", "bogus", "profile"]
    )
    assert.deepEqual(JSON.parse(JSON.stringify(dup)), {
        bays: [["profile"], ["media", "notes"], ["controls", "telemetry"]],
        hidden: ["calendar"]
    })
})

check("moveCard-across-bays-and-empty-bay", () => {
    let state = L.normalizeLayout(L.DEFAULT_BAYS, [])
    // Move controls & telemetry out of bay 2 so bay 2 becomes empty
    state = L.moveCard(state.bays, state.hidden, "controls", 0, 0)
    state = L.moveCard(state.bays, state.hidden, "telemetry", 1, 2)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[2])), [])
    assert.equal(L.findCardBay(state.bays, "controls"), 0)
    // Move back into empty bay 2
    state = L.moveCard(state.bays, state.hidden, "controls", 2, 0)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[2])), ["controls"])
    assert.equal(L.findCardBay(state.bays, "controls"), 2)
})

check("moveCardByDelta-and-hide-show-fallback", () => {
    let state = L.normalizeLayout(L.DEFAULT_BAYS, [])
    state = L.moveCardByDelta(state.bays, state.hidden, "profile", 0, 1)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[0])), ["calendar", "profile"])
    state = L.moveCardByDelta(state.bays, state.hidden, "profile", 1, 0)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[1])), ["media", "profile", "notes"])
    // Hide controls -> findCardBay falls back to 2
    state = L.hideCard(state.bays, state.hidden, "controls")
    assert.deepEqual(JSON.parse(JSON.stringify(state.hidden)), ["controls"])
    assert.equal(L.findCardBay(state.bays, "controls"), 2)
    state = L.showCard(state.bays, state.hidden, "controls", 2)
    assert.deepEqual(JSON.parse(JSON.stringify(state.hidden)), [])
    assert.equal(L.findCardBay(state.bays, "controls"), 2)
})

check("profile-normalize-and-metrics", () => {
    const j = v => JSON.parse(JSON.stringify(v))
    assert.deepEqual(j(L.normalizeProfile(null)), { avatarPx: 36, bannerPx: 98, span: "card", fetch: true })
    // old S/M/L steps migrate; dragged pixels win and clamp
    assert.deepEqual(j(L.normalizeProfile({ avatar: "l", banner: "xl", span: "wide", fetch: false })), { avatarPx: 72, bannerPx: 98, span: "wide", fetch: false })
    assert.deepEqual(j(L.normalizeProfile({ avatarPx: 500, bannerPx: 10.6 })), { avatarPx: 120, bannerPx: 80, span: "card", fetch: true })
    assert.deepEqual(j(L.profileMetrics({})), { avatarPx: 36, bannerPx: 98, wide: false, fetch: true })
    assert.deepEqual(j(L.profileMetrics({ avatarPx: 52, bannerPx: 196, span: "wide" })), { avatarPx: 52, bannerPx: 196, wide: true, fetch: true })
    // a large avatar never outgrows a short banner
    assert.equal(L.profileMetrics({ avatarPx: 72, bannerPx: 80 }).bannerPx, 106)
    assert.equal(L.clampProfile("avatar", 12), 28)
    assert.equal(L.spanAfterDrag("card", 41), "wide")
    assert.equal(L.spanAfterDrag("card", 30), "card")
    assert.equal(L.spanAfterDrag("wide", -41), "card")
    assert.equal(L.spanAfterDrag("wide", 100), "wide")
})

check("wide-profile-visible-and-real-index", () => {
    const bay = ["profile", "calendar", "notes"]
    assert.deepEqual(JSON.parse(JSON.stringify(L.visibleCards(bay, "profile"))), ["calendar", "notes"])
    assert.equal(L.realIndex(bay, "profile", 0), 1)
    assert.equal(L.realIndex(bay, "profile", 1), 2)
    assert.equal(L.realIndex(bay, "profile", 2), 3)
    assert.equal(L.realIndex(["calendar"], "profile", 0), 0)
    assert.equal(L.realIndex(bay, "", 1), 1)
    // moving up past the hidden wide profile hops over it; nothing moves onto it
    let st = L.normalizeLayout([["calendar", "profile", "notes"], ["media"], ["controls", "telemetry"]], [])
    st = L.moveCardByDelta(st.bays, st.hidden, "notes", 0, -1, "profile")
    assert.deepEqual(JSON.parse(JSON.stringify(st.bays[0])), ["notes", "calendar", "profile"])
    st = L.moveCardByDelta([["profile", "calendar"], [], []], [], "calendar", 0, -1, "profile")
    assert.deepEqual(JSON.parse(JSON.stringify(st.bays[0])), ["profile", "calendar"])
})

check("clampSlabWidth-breakpoints", () => {
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(1920))), { twoCol: false, panelW: 820 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(920))), { twoCol: false, panelW: 820 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(900))), { twoCol: true, panelW: 600 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(500))), { twoCol: true, panelW: 476 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(400))), { twoCol: true, panelW: 376 })
})

check("monthGrid-dec-2026-and-leap-feb-2024", () => {
    const dec = L.monthGrid(2026, 11, new Date(2026, 11, 1))
    assert.equal(dec.length, 42)
    // Dec 1, 2026 is Tuesday -> index 1 (Monday-first: index 0 is Nov 30)
    assert.equal(dec[0].day, 30)
    assert.equal(dec[0].inMonth, false)
    assert.equal(dec[1].day, 1)
    assert.equal(dec[1].inMonth, true)
    assert.equal(dec[1].isToday, true)
    assert.equal(dec[31].day, 31)
    assert.equal(dec[31].inMonth, true)

    // Feb 2024 leap year: Feb 1 is Thursday (index 3), has 29 days -> Feb 29 at index 31
    const feb = L.monthGrid(2024, 1, new Date(2026, 11, 1))
    assert.equal(feb[3].day, 1)
    assert.equal(feb[3].inMonth, true)
    assert.equal(feb[31].day, 29)
    assert.equal(feb[31].inMonth, true)
    assert.equal(feb[32].day, 1)
    assert.equal(feb[32].inMonth, false)
})

check("sortNotes-pinned-first-then-updated", () => {
    const sorted = L.sortNotes([
        { id: "1", text: "a", pinned: false, done: false, updatedAt: 10 },
        { id: "2", text: "b", pinned: true, done: false, updatedAt: 5 },
        { id: "3", text: "c", pinned: false, done: false, updatedAt: 20 },
        { id: "4", text: "d", pinned: true, done: false, updatedAt: 15 }
    ])
    assert.deepEqual(sorted.map(n => n.id), ["4", "2", "3", "1"])
})

const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) {
    console.error("[!] quickshell/qs not found")
    process.exit(3)
}

function runServiceTest() {
    return new Promise((resolve, reject) => {
        const dir = mkdtempSync(join(tmpdir(), "cham-cc-svc-"))
        const homeDir = join(dir, "home")
        const binDir = join(dir, "bin")
        const runDir = join(dir, "run")
        const shellDir = join(dir, "shell")
        const imgFile = join(dir, "picked-banner.png")
        writeFileSync(imgFile, "fake-png")

        mkdirSync(join(homeDir, ".config"), { recursive: true })
        mkdirSync(join(homeDir, ".cache"), { recursive: true })
        mkdirSync(binDir, { recursive: true })
        mkdirSync(runDir, { recursive: true })
        mkdirSync(join(shellDir, "services"), { recursive: true })
        mkdirSync(join(shellDir, "modules/bento"), { recursive: true })
        mkdirSync(join(shellDir, "tools"), { recursive: true })

        symlinkSync(join(root, "services/ControlCenterService.qml"), join(shellDir, "services/ControlCenterService.qml"))
        symlinkSync(join(root, "modules/bento/ControlCenterLayout.js"), join(shellDir, "modules/bento/ControlCenterLayout.js"))
        symlinkSync(join(root, "tools/pick-image.sh"), join(shellDir, "tools/pick-image.sh"))

        const zenityMock = join(binDir, "zenity")
        writeFileSync(zenityMock, `#!/usr/bin/env bash\necho ${JSON.stringify(imgFile)}\n`)
        chmodSync(zenityMock, 0o755)

        writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import "services"

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    Component.onCompleted: {
        ControlCenterService.moveCard("notes", 0, 0)
        ControlCenterService.addNote("First note")
        ControlCenterService.addNote("Pinned note")
        const lastId = ControlCenterService.notes[0].id
        ControlCenterService.toggleNotePin(lastId)
        ControlCenterService.updateNote(lastId, "Edited pinned note")
        ControlCenterService.updateNote(lastId, "   ")
        ControlCenterService.setQuickControl(0, "mic")
        ControlCenterService.setQuickControl(1, "dnd")
        ControlCenterService.setCalendarPath("/tmp/example.ics")
        ControlCenterService.pickImage("banner")
        waitPick.start()
    }
    Timer {
        id: waitPick
        interval: 450
        onTriggered: {
            if (ControlCenterService.pickingImage) { root.fail("still picking"); return }
            if (ControlCenterService.bannerPath !== ${JSON.stringify(imgFile)}) {
                root.fail("bannerPath=" + ControlCenterService.bannerPath); return
            }
            if (ControlCenterService.syncBannerWithWallpaper) {
                root.fail("syncBannerWithWallpaper did not turn off"); return
            }
            if (ControlCenterService.bays[0][0] !== "notes") {
                root.fail("bays[0][0]=" + ControlCenterService.bays[0][0]); return
            }
            if (ControlCenterService.notes.length !== 2 || !ControlCenterService.notes[0].pinned) {
                root.fail("notes state wrong"); return
            }
            console.log("CHECK_PASS service-roundtrip")
            Qt.quit()
        }
    }
}
`)

        const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen", PATH: `${binDir}:${process.env.PATH || ""}` }
        delete env.WAYLAND_DISPLAY
        delete env.DBUS_SESSION_BUS_ADDRESS

        const proc = spawn(qsBin, ["--no-color", "-p", shellDir], { env })
        let out = ""
        proc.stdout.on("data", d => { out += d.toString() })
        proc.stderr.on("data", d => { out += d.toString() })
        const timer = setTimeout(() => { proc.kill("SIGKILL") }, 8000)

        proc.on("close", (code) => {
            clearTimeout(timer)
            try {
                const lines = out.split(/\r?\n/)
                const unexpected = lines.filter(l => /\b(ERROR|WARN|FATAL)\b/.test(l) || /TypeError|ReferenceError|SyntaxError/.test(l))
                const fails = lines.filter(l => l.includes("CHECK_FAIL"))
                const ok = code === 0 && lines.some(l => l.includes("CHECK_PASS service-roundtrip")) && fails.length === 0 && unexpected.length === 0
                if (!ok) {
                    reject(new Error(`service test failed: fails=${fails.join(";")} unexpected=${unexpected.join(";")} out=${out}`))
                    return
                }
                const ccJson = JSON.parse(readFileSync(join(homeDir, ".local/state/chameleon/control-center.json"), "utf8"))
                const notesJson = JSON.parse(readFileSync(join(homeDir, ".local/state/chameleon/notes.json"), "utf8"))
                assert.equal(ccJson.bays[0][0], "notes")
                assert.equal(ccJson.bannerPath, imgFile)
                assert.equal(ccJson.syncBannerWithWallpaper, false)
                assert.equal(notesJson.notes.length, 2)
                assert.equal(notesJson.notes[0].text, "Edited pinned note")
                assert.deepEqual(ccJson.quickControls, ["mic", "dnd", "bt", "glass", "night", "caffeine"])
                assert.equal(ccJson.calendarPath, "/tmp/example.ics")
                resolve()
            } catch (e) {
                reject(e)
            } finally {
                rmSync(dir, { recursive: true, force: true })
            }
        })
    })
}

await runServiceTest()
passed++
console.log("PASS service-roundtrip")

function runPanelIntegrationTest() {
    return new Promise((resolve, reject) => {
        const dir = mkdtempSync(join(tmpdir(), "cham-cc-panel-"))
        const homeDir = join(dir, "home")
        const binDir = join(dir, "bin")
        const runDir = join(dir, "run")
        const shellDir = join(dir, "shell")

        mkdirSync(join(homeDir, ".config"), { recursive: true })
        mkdirSync(join(homeDir, ".cache"), { recursive: true })
        mkdirSync(binDir, { recursive: true })
        mkdirSync(runDir, { recursive: true })
        mkdirSync(shellDir, { recursive: true })

        symlinkSync(join(root, "services"), join(shellDir, "services"))
        symlinkSync(join(root, "components"), join(shellDir, "components"))
        symlinkSync(join(root, "modules"), join(shellDir, "modules"))
        symlinkSync(join(root, "tools"), join(shellDir, "tools"))

        // Stub cava so SpectrumVis holding AudioService.spectrumUsers stays deterministic
        const cavaMock = join(binDir, "cava")
        writeFileSync(cavaMock, "#!/usr/bin/env bash\nsleep 10 & wait\n")
        chmodSync(cavaMock, 0o755)

        writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import "services"
import "modules/bento"
import "modules/bento/BentoLogic.js" as BentoLogic
import "modules/bento/ControlCenterLayout.js" as LayoutMath

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    FloatingWindow {
        id: win
        implicitWidth: 860
        implicitHeight: 520
        visible: true

        QtObject {
            id: stubBar
            property string barId: "top"
            property bool isBottom: false
            property bool prismRimOn: false
            property point windowOrigin: Qt.point(0, 0)
            property string bentoView: "home"
            property real bentoAnchorX: 960
            property real width: 1920
            function openBento(v) { bentoView = v || "home" }
        }

        QtObject {
            id: stubPanel
            readonly property var bar: stubBar
            readonly property string view: stubBar.bentoView
            readonly property bool opensUp: false
            readonly property bool cockpit: false
            readonly property var slabSize: LayoutMath.clampSlabWidth(stubBar.width)
            readonly property bool twoCol: slabSize.twoCol
            readonly property real panelW: slabSize.panelW
            readonly property real maxH: 520
            readonly property bool centerAnchored: true
            readonly property int drillBayIndex: LayoutMath.findCardBay(ControlCenterService.bays, "controls")
            readonly property real glintValue: 0
            readonly property point prismOrigin: Qt.point(0, 0)
            readonly property bool visible: slabLoader.item !== null
            property string pwTargetSsid: ""
            property string prevView: ""
            property real slideT: 1
            property int slideDir: 1
            readonly property bool sliding: false
            property bool editLayout: false
            property int textFocusCount: 0
            property string dragCardId: ""
            property real dragX: 0
            property real dragY: 0
            property int dropBay: -1
            property int dropIndex: 0
            signal changed()
            function registerTextFocus(on) { textFocusCount = Math.max(0, textFocusCount + (on ? 1 : -1)) }
            function openSubView(v) { editLayout = false; stubBar.openBento(v) }
            function back() { if (editLayout) editLayout = false; else if (view !== "home") stubBar.openBento("home") }
            function requestClose() { stubBar.bentoView = "" }
            function handleKey(t) {
                if (textFocusCount > 0) return ""
                if (String(t || "").toLowerCase() === "e") { editLayout = !editLayout; return "toggle-edit" }
                const a = BentoLogic.keyAction(t)
                if (a.indexOf("view-") === 0) openSubView(a.slice(5))
                return a
            }
            function beginDrag(c, pt) { dragCardId = c; dragX = pt.x; dragY = pt.y }
            function updateDrag(pt) { dragX = pt.x; dragY = pt.y }
            function endDrag() { dragCardId = "" }
            function cancelDrag() { dragCardId = "" }
        }

        BentoViews { id: viewsObj; panel: stubPanel }

        Loader {
            id: slabLoader
            sourceComponent: stubBar.bentoView !== "" ? slabComp : null
        }
        Component {
            id: slabComp
            BentoSlab { panel: stubPanel; views: viewsObj }
        }
    }

    Timer {
        id: step1
        interval: 350; running: true
        onTriggered: {
            const s = slabLoader.item
            if (!s) { root.fail("slab failed to mount"); return }
            if (stubPanel.panelW !== 820 || stubPanel.twoCol) { root.fail("unexpected size panelW=" + stubPanel.panelW + " twoCol=" + stubPanel.twoCol); return }
            if (stubPanel.drillBayIndex !== 2) { root.fail("drillBayIndex=" + stubPanel.drillBayIndex); return }
            if (AudioService.spectrumUsers !== (MprisService.playing ? 1 : 0)) {
                root.fail("AudioService.spectrumUsers=" + AudioService.spectrumUsers); return
            }
            if (!s.findCardControl("mediaRow") || !s.findCardControl("glassTile")) {
                root.fail("QA card controls missing"); return
            }

            // Test drill-down follow when controls moves and hides
            ControlCenterService.moveCard("controls", 0, 0)
            if (stubPanel.drillBayIndex !== 0) { root.fail("drillBayIndex after move=" + stubPanel.drillBayIndex); return }
            ControlCenterService.hideCard("controls")
            if (stubPanel.drillBayIndex !== 2) { root.fail("drillBayIndex fallback after hide=" + stubPanel.drillBayIndex); return }
            ControlCenterService.resetLayout()
            if (stubPanel.drillBayIndex !== 2) { root.fail("drillBayIndex after reset=" + stubPanel.drillBayIndex); return }

            // Test typing-focus guard
            stubPanel.registerTextFocus(true)
            if (stubPanel.handleKey("w") !== "" || stubPanel.handleKey("e") !== "") { root.fail("shortcut fired during textFocus"); return }
            stubPanel.registerTextFocus(false)
            if (stubPanel.handleKey("e") !== "toggle-edit" || !stubPanel.editLayout) { root.fail("edit toggle failed"); return }
            stubPanel.openSubView("wifi")
            if (stubPanel.editLayout || stubBar.bentoView !== "wifi") { root.fail("openSubView failed"); return }
            stubPanel.back()
            if (stubBar.bentoView !== "home") { root.fail("back from wifi failed"); return }

            // Test < 920px 2-column collapse
            stubBar.width = 800
            if (!stubPanel.twoCol || stubPanel.panelW !== 600) { root.fail("2-col collapse failed twoCol=" + stubPanel.twoCol + " w=" + stubPanel.panelW); return }

            // Unload and verify spectrum refcount returns to 0
            stubBar.bentoView = ""
            step2.start()
        }
    }

    Timer {
        id: step2
        interval: 200
        onTriggered: {
            if (slabLoader.item !== null) { root.fail("slab still loaded"); return }
            if (AudioService.spectrumUsers !== 0) {
                root.fail("refcount leak spec=" + AudioService.spectrumUsers)
                return
            }
            console.log("CHECK_PASS panel-integration")
            Qt.quit()
        }
    }
}
`)

        const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen", PATH: `${binDir}:${process.env.PATH || ""}` }
        delete env.WAYLAND_DISPLAY
        delete env.DBUS_SESSION_BUS_ADDRESS

        const proc = spawn(qsBin, ["--no-color", "-p", shellDir], { env })
        let out = ""
        proc.stdout.on("data", d => { out += d.toString() })
        proc.stderr.on("data", d => { out += d.toString() })
        const timer = setTimeout(() => { proc.kill("SIGKILL") }, 10000)

        proc.on("close", (code) => {
            clearTimeout(timer)
            try {
                const lines = out.split(/\r?\n/)
                const unexpected = lines.filter(l =>
                    (/\b(ERROR|WARN|FATAL)\b/.test(l) || /TypeError|ReferenceError|SyntaxError/.test(l))
                    && !l.includes("quickshell.service.")
                    && !l.includes("This plugin does not support setting window masks")
                    && !l.includes("Hyprland")
                    && !l.includes("nmcli")
                    && !l.includes("bluetoothctl")
                )
                const fails = lines.filter(l => l.includes("CHECK_FAIL"))
                const ok = code === 0 && lines.some(l => l.includes("CHECK_PASS panel-integration")) && fails.length === 0 && unexpected.length === 0
                if (!ok) {
                    reject(new Error(`panel integration failed: fails=${fails.join(";")} unexpected=${unexpected.join(";")} out=${out}`))
                    return
                }
                resolve()
            } finally {
                rmSync(dir, { recursive: true, force: true })
            }
        })
    })
}

await runPanelIntegrationTest()
passed++
console.log("PASS panel-integration")
console.log(`ALL ${passed} CHECKS PASSED`)
