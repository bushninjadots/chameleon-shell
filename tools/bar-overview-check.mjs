#!/usr/bin/env node
// bar-overview-check — offscreen smoke test for the horizontal bar workspace overview (modules/overview/GridOverview):
// one row (never wraps), 12 workspaces overflow horizontally and the current card is scrolled into view, card→card drag
// moves a window, click focuses, middle-click closes, a card click switches + asks to close, Tab leaves the bay.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const fail = (m) => { failed++; console.log("FAIL " + m) }
const moduleSrc = readFileSync(join(root, "modules/bar/OverviewModule.qml"), "utf8")
const titleSrc = readFileSync(join(root, "modules/bar/TitleModule.qml"), "utf8")
const workspacesSrc = readFileSync(join(root, "modules/bar/WorkspacesModule.qml"), "utf8")
if (!moduleSrc.includes('root.ov.style === "strip" ? "strip" : "pins"')) fail("bar overview must preserve live editor style selection")
if (/wsTint|hslSaturation/.test(moduleSrc)) fail("workspace cells must not hue-step tints")
if (!moduleSrc.includes("workspaceCell.current ? Theme.signal") || !moduleSrc.includes("Theme.elevated : Theme.surface")
    || !moduleSrc.includes("Theme.hairline") || !moduleSrc.includes("pinCell.current ? Theme.signal : Theme.textSecondary"))
    fail("inactive workspace cells must be neutral and the active cell solid Theme.signal")
if (!moduleSrc.includes("model: 5") || !moduleSrc.includes("width: 24") || !moduleSrc.includes("height: 24")
    || !moduleSrc.includes("Open workspace overview") || moduleSrc.includes("BarWell {")) fail("notch workspace strip must be five 24px cells with an overview affordance")
if (!titleSrc.includes('toggleNamed("overview"') || !workspacesSrc.includes('toggleNamed("overview"')) fail("title and active-workspace triggers must open the bar island")

// ---- pure math ----
{
    const src = readFileSync(join(root, "modules/overview/OverviewMath.js"), "utf8").replace(/^\.pragma library/m, "")
    const ctx = {}
    vm.createContext(ctx)
    vm.runInContext(src, ctx)
    const scr = { x: 0, y: 0, w: 1920, h: 1080 }
    const m = ctx.cardMetrics(scr, "strip")
    if (m.h !== 166 || m.w < 220 || m.w > 232 || m.w <= m.miniW) fail("stripMetrics " + JSON.stringify(m))
    const p = ctx.cardMetrics(scr, "pins")
    if (p.h !== 139 || p.w !== 188 || p.pad !== 10) fail("pinMetrics " + JSON.stringify(p))
    if (ctx.rowWidth(12, scr, 8) <= 1400) fail("12 cards should overflow 1400px")
    if (ctx.gridCols(13, scr, 1680 - 48, 12) !== 5) fail("pins should fit 5 across")
    if (ctx.gridWidth(5, scr, 12) !== 5 * p.w + 4 * 12) fail("grid width")
    const bp = readFileSync(join(root, "modules/island/BarPopoutMath.js"), "utf8").replace(/^\.pragma library/m, "").replace(/^\.import .*$/mg, "")
    const bctx = {}
    vm.createContext(bctx)
    const B = vm.runInContext(bp + "\n;({ centralNotch })", bctx)
    const centre = B.centralNotch([{ edge: "bottom", pos: 0.2, width: 200 }, { edge: "bottom", pos: 0.5, width: 300 },
                                   { edge: "bottom", pos: 0.82, width: 260 }], 0, 1920)
    if (!centre || centre.cx !== 960 || centre.w !== 300) fail("overview joins the centre notch " + JSON.stringify(centre))
    // multi-monitor: each bar lists its own monitor's workspaces, padded with ids no monitor uses
    const ents = [{ id: 1, mon: 0 }, { id: 2, mon: 0 }, { id: 3, mon: 1 }, { id: 4, mon: 1 }, { id: 7, mon: 1 }]
    const m0 = ctx.monitorSlots(ents, 0, 2, 5).map(w => w.id), m1 = ctx.monitorSlots(ents, 1, 7, 5).map(w => w.id)
    if (JSON.stringify(m0) !== "[1,2,5,6,8]") fail("monitorSlots monitor 0 " + JSON.stringify(m0))
    if (JSON.stringify(m1) !== "[3,4,5,6,7]") fail("monitorSlots monitor 1 " + JSON.stringify(m1))
    const big = Array.from({ length: 9 }, (_, i) => ({ id: i + 1, mon: 0 }))
    const mb = ctx.monitorSlots(big, 0, 9, 5).map(w => w.id)
    if (JSON.stringify(mb) !== "[5,6,7,8,9]") fail("monitorSlots window around the active one " + JSON.stringify(mb))
    if (ctx.nextFreeId(ents, [{ id: 8 }]) !== 9) fail("nextFreeId")
    if (!failed) console.log("PASS bar overview math")
}

const dir = mkdtempSync(join(tmpdir(), "bar-overview-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.overview
import qs.modules.island
import qs.modules.bar

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    property var moved: []
    property var focused: []
    property var went: []
    property int closed: 0
    function done() { console.log("CHECK_OK bar-overview"); Qt.quit() }
    FloatingWindow {
        implicitWidth: 1400; implicitHeight: 700; visible: true
        GridOverview {
            id: ov
            width: parent.width
            height: ov.implicitHeight
            open: true
            live: false
            workspaces: Array.from({ length: 12 }, (_, i) => ({ id: i + 1, name: i === 8 ? "nine" : String(i + 1) }))
            activeId: 9
            focusedAddress: "0xa"
            screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
            reserved: [0, 40, 0, 0]
            clients: [
                { address: "0xa", class: "kitty", title: "term", workspace: { id: 1 }, at: [10, 50], size: [940, 1020], focusHistoryID: 1 },
                { address: "0xb", class: "firefox", title: "web", workspace: { id: 1 }, at: [960, 50], size: [950, 1020], focusHistoryID: 0 },
                { address: "0xc", class: "mpv", title: "video", workspace: { id: 2 }, at: [300, 200], size: [800, 450], floating: true, focusHistoryID: 2 }
            ]
            onMoveWindow: (a, w) => root.moved.push(a + ">" + w)
            onFocusWindow: a => root.focused.push(a)
            onGoWorkspace: id => root.went.push(id)
            onCloseWindowRequested: a => root.went.push("close:" + a)
            onCloseRequested: root.closed++
        }
    }
    FloatingWindow {
        implicitWidth: 1200; implicitHeight: 500; visible: false
        Loader { id: moduleLoader; source: "modules/bar/OverviewModule.qml" }
        OverviewBody {
            id: pinsBody
            anchors.fill: parent
            active: false
            module: ({ overviewStyle: "pins" })
        }
    }
    FloatingWindow {
        implicitWidth: 1400; implicitHeight: 700; visible: false
        Item {
            id: mockBar
            anchors.fill: parent
            property string barId: "top"
            property string outputName: "TEST-1"
            property bool isBottom: false
            property bool isRuler: false
            property string shape: "notch"
            property bool single: true
            property bool bezelMerged: false
            property real barH: 30
            property real barSurfaceH: 38
            property real inset: 6
            property real floatRim: 0
            property var screen: null
            property var notchList: [{ edge: "bottom", pos: 0.5, width: 300, depth: 28, slope: 28, radius: 0, modules: [] }]
            property string bentoView: ""
            property bool keyMode: false
            property bool dotEnabled: false
            property bool prismRimOn: false
            property var chassis: null
            property var popouts: stage
            function anySlotAt() { return false }
            function sectionAt() { return "center" }
            Item {
                id: ovTrigger
                x: 690; y: 4; width: 40; height: 24
                property var bar: mockBar
                property string moduleKey: "top.notch0.overview"
                property string overviewStyle: "pins"
                property string density: "compact"
                function hostInfo() { return { kind: "notch", T: 34, x1: 660, x2: 740, mid: 700 } }
            }
            BarPopoutStage { id: stage; bar: mockBar; anchors.fill: parent }
        }
    }
    Timer {
        interval: 1200; running: true
        onTriggered: {
            if (pinsBody.style !== "pins") { root.fail("body style override " + pinsBody.style); return }
            if (pinsBody.panelW <= 0 || pinsBody.panelW > 1000 || pinsBody.wsList.length !== 5) { root.fail("body island/slots " + pinsBody.panelW + "/" + pinsBody.wsList.length); return }
            if (pinsBody.meta !== "" || pinsBody.metaColor === undefined) { root.fail("body meta contract"); return }
            if (moduleLoader.status !== Loader.Ready) { root.fail("OverviewModule load " + moduleLoader.status); return }
            if (moduleLoader.item.overviewStyle !== "pins") { root.fail("OverviewModule default style " + moduleLoader.item.overviewStyle); return }
            if (moduleLoader.item.implicitWidth > 170 || moduleLoader.item.implicitHeight < 24) {
                root.fail("notch workspace strip does not fit compact content width: " + moduleLoader.item.implicitWidth + "x" + moduleLoader.item.implicitHeight); return
            }
            if (moduleLoader.item.implicitWidth <= 0) { root.fail("OverviewModule has no width"); return }
            moduleLoader.item.barId = "top"; moduleLoader.item.moduleKey = "top.left.overview"
            const err = ShellState.setModule("top.left.overview", "style", "pins")
            if (err) { root.fail("setModule style: " + err); return }
            if (moduleLoader.item.overviewStyle !== "pins") { root.fail("override style did not reach the module: " + moduleLoader.item.overviewStyle); return }
            ShellState.resetModule("top.left.overview", "style")
            stage.show("overview", ovTrigger, null, true)
            if (!stage.open || stage.current !== "overview" || !stage.page) { root.fail("stage overview page " + stage.current); return }
            if (!stage.notchHosted || Math.abs(stage.notchCx - mockBar.width / 2) > 1) { root.fail("overview did not join the centre notch: " + stage.notchCx); return }
            // one notch-join rule (BarPopoutMath.notchJoin): the page hangs from the notch's flat floor, so its minimum width is
            // the floor (300 - 2 * 28 slope) less both flares and 8 px: 208. It used to take the whole notch width (300).
            if (stage.notchW !== 208) { root.fail("overview notch width " + stage.notchW); return }
            if (ov.slotList.length !== 12) { root.fail("slots " + ov.slotList.length); return }
            if (ov.cardH < 128 || ov.rowW <= ov.width) { root.fail("expected strip test row h=" + ov.cardH + " row=" + ov.rowW + " w=" + ov.width); return }
            const cur = ov.focusCard
            if (cur !== 8) { root.fail("open focus current index " + cur); return }
            const cc = ov.cardItem(cur), p = cc.mapToItem(ov, 0, 0)
            if (p.y !== 10) { root.fail("strip test card y=" + p.y); return }
            if (p.x < -0.5 || p.x + cc.width > ov.width + 0.5) { root.fail("current card not scrolled into view x=" + p.x + " w=" + cc.width); return }
            ov.moveCard(1)
            if (ov.focusCard !== 9) { root.fail("moveCard"); return }
            const c9 = ov.cardItem(9), p9 = c9.mapToItem(ov, 0, 0)
            if (p9.x < -0.5 || p9.x + c9.width > ov.width + 0.5) { root.fail("moved card not visible x=" + p9.x); return }
            ov.focusCard = 0; ov.focusWin = -1
            ov.stepWindow(1)
            if (ov.focusWin !== 0) { root.fail("moveWindow " + ov.focusWin); return }
            ov.activate()
            if (root.focused[0] !== "0xa") { root.fail("activate window " + JSON.stringify(root.focused)); return }
            const c0 = ov.cardItem(0), c2 = ov.cardItem(2)
            const start = c0.mapToItem(ov, 40, 40), target = c2.mapToItem(ov, c2.width / 2, c2.height / 2)
            const rect = { addr: "0xa", title: "term", cls: "kitty", x: 0, y: 0, w: 100, h: 60, z: 0, hidden: false, floating: false, tr: 6, bl: 2 }
            ov.grab(c0, rect, c0, start.x, start.y)
            ov.dragTo(start.x + 30, start.y + 30)
            if (!ov.dragActive || ov.dragAddr !== "0xa") { root.fail("drag did not lift"); return }
            ov.dragTo(target.x, target.y)
            if (ov.dropWs !== 3) { root.fail("dropWs " + ov.dropWs); return }
            ov.release()
            if (root.moved[0] !== "0xa>3") { root.fail("drop move " + JSON.stringify(root.moved)); return }
            if (ov.dragActive || ov.dragAddr !== "" || ov.dropWs !== -1) { root.fail("drag state not cleared"); return }
            const r2 = { addr: "0xb", title: "web", cls: "firefox", x: 0, y: 0, w: 100, h: 60, z: 0, hidden: false, floating: false, tr: 6, bl: 2 }
            ov.grab(c0, r2, c0, start.x, start.y)
            ov.release()
            if (root.focused[1] !== "0xb") { root.fail("click focus " + JSON.stringify(root.focused)); return }
            ov.closeWindow("0xb")
            if (root.went.indexOf("close:0xb") < 0) { root.fail("middle close"); return }
            ov.pick(0)
            if (root.went.indexOf(1) < 0 || root.closed !== 1) { root.fail("pick go/close " + JSON.stringify(root.went) + " closed=" + root.closed); return }
            if (ov.handleKey({ key: Qt.Key_Tab, modifiers: 0 }) || ov.handleKey({ key: Qt.Key_Backtab, modifiers: 0 })) { root.fail("Tab must leave the bay"); return }
            if (!ov.handleKey({ key: Qt.Key_Right, modifiers: 0 })) { root.fail("arrows must move between cards"); return }
            const shot = "${process.env.BAR_OVERVIEW_SHOT || ""}"
            if (shot) { ov.grabToImage(r => r.saveToFile(shot.replace(/\\.png$/, "-strip.png"))); styleTimer.start() }
            else { ov.style = "pins"; pinsTimer.start() }
        }
    }
    Timer { id: styleTimer; interval: 350; onTriggered: { ov.style = "pins"; pinsTimer.start() } }
    Timer {
        id: pinsTimer; interval: 500
        onTriggered: {
            if (!ov.pins || ov.cardW < 100 || ov.cardW > ov.width || ov.cardH < 100) { root.fail("pins card metrics " + ov.cardW + "x" + ov.cardH); return }
            if (!stage.page || !stage.page.body || stage.page.body.style !== "pins") { root.fail("stage body style"); return }
            if (stage.page.panelW < 700 || stage.page.implicitHeight <= 0) { root.fail("stage overview page sizing " + stage.page.panelW + "x" + stage.page.implicitHeight); return }
            stage.close()
            stage.toggle("overview", ovTrigger, null, false)
            if (!stage.open || stage.pinned) { root.fail("overview click must open unpinned for pointer-leave close"); return }
            stage.toggle("overview", ovTrigger, null, false)
            if (stage.open) { root.fail("second overview click must close the island"); return }
            if (ov.pinCols !== 5 || ov.gridRows !== 3) { root.fail("pins grid " + ov.pinCols + "x" + ov.gridRows); return }
            const c5 = ov.cardItem(5)
            if (!c5) { root.fail("pins card 5 missing"); return }
            if (Math.round(c5.y) !== ov.cardH + ov.gap) { root.fail("pins row wrap y=" + c5.y + " expected=" + (ov.cardH + ov.gap)); return }
            ov.focusCard = 11; ov.focusWin = -1
            ov.maxHeight = 300
            Qt.callLater(() => {
                ov.ensureCard(11)
                const c12 = ov.cardItem(11), p12 = c12.mapToItem(ov, 0, 0)
                if (p12.y < 0 || p12.y + c12.height > ov.height + 0.5) { root.fail("pins last card not scrolled into view y=" + p12.y + " h=" + ov.height); return }
                const a = ov.cardItem(0), b = ov.cardItem(1)
                const start = a.mapToItem(ov, 40, 40), target = b.mapToItem(ov, b.width / 2, b.height / 2)
                const rect = { addr: "0xa", title: "term", cls: "kitty", x: 0, y: 0, w: 100, h: 60, z: 0, hidden: false, floating: false, tr: 6, bl: 2 }
                ov.grab(a, rect, a, start.x, start.y)
                ov.dragTo(start.x + 30, start.y + 30)
                ov.dragTo(target.x, target.y)
                if (ov.dropWs !== 2) { root.fail("pins dropWs " + ov.dropWs); return }
                ov.release()
                if (root.moved[root.moved.length - 1] !== "0xa>2") { root.fail("pins drop move " + JSON.stringify(root.moved)); return }
                for (const p of ["modules/island/OverviewBody.qml", "modules/island/OverviewPopup.qml",
                                 "modules/bar/OverviewModule.qml", "modules/overview/GridOverview.qml", "modules/overview/GridCard.qml",
                                 "modules/overview/WorkspaceMini.qml", "modules/overview/MiniWindow.qml", "modules/bar/WorkspacesModule.qml",
                                 "modules/bento/cards/WorkspacesCard.qml", "components/WindowFeedHold.qml"]) {
                    const c = Qt.createComponent(Qt.resolvedUrl(p), Component.PreferSynchronous)
                    if (c.status === Component.Error) { root.fail("compile " + p + ": " + c.errorString()); return }
                }
                const shot = "${process.env.BAR_OVERVIEW_SHOT || ""}"
                if (shot) ov.grabToImage(r => { r.saveToFile(shot.replace(/\\.png$/, "-pins.png")); root.done() })
                else root.done()
            })
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 30000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.hyprland\.ipc.*Error making request|quickshell\.ipc: Failed to start IPC server|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|qrc:|file:)|ERROR|WARN scene:|WARN qml:/i.test(l))
    const pass = out.includes("CHECK_OK bar-overview") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL bar overview smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-40) }, null, 1)) }
    else console.log("PASS bar overview smoke")
    if (process.env.OVERVIEW_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
