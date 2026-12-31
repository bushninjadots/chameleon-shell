#!/usr/bin/env node
// bar-popouts-check — unit + offscreen Quickshell runtime check for chameleon-x3l
// Verifies BarPopoutMath.js, BarPopoutStage.qml, BarPopoutPage.qml, shared *Body.qml,
// and compiles DynamicBar.qml / SideRailBar.qml / standalone *Popup.qml with zero QML errors.
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { runInNewContext } from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"

const worktreeRoot = new URL("..", import.meta.url).pathname.replace(/\/$/, "")
const mathSrc = readFileSync(join(worktreeRoot, "modules/island/BarPopoutMath.js"), "utf8")
const ccSrc = readFileSync(join(worktreeRoot, "components/ContinuousCorner.js"), "utf8").replace(/^\.pragma library\s*/m, "")
const f2 = v => Number(v).toFixed(2)
const CC = runInNewContext(ccSrc + "\n;({ via, arc, at })", { Math, String })
const M = runInNewContext(mathSrc.replace(/^\.pragma library\s*/m, "").replace(/^\.import .*$/mg, "") + "\n;({ clampedCenterX, flareRadius, sideFlares, shoulderRise, panelSvg, revealOpacity, revealScale, notchAt, hoverOpens, flushWithHost })", { Math, Number, isFinite, CC })

let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// 1. Pure BarPopoutMath unit checks
ok("clampedCenterX keeps 14+6px margin on left", M.clampedCenterX(10, 380, 1920, 14, 6) === 20)
ok("clampedCenterX keeps 14+6px margin on right", M.clampedCenterX(1910, 380, 1920, 14, 6) === 1920 - 380 - 20)
ok("clampedCenterX centers inside bar", M.clampedCenterX(960, 380, 1920, 14, 6) === 770)

ok("flushWithHost pulls an edge that would land on the island's corner flush with its wall",
    M.flushWithHost(110, 380, 100, 700, 24) === 100 && M.flushWithHost(310, 380, 100, 700, 24) === 320)
ok("flushWithHost leaves a clear or overhanging edge alone",
    M.flushWithHost(200, 380, 100, 700, 24) === 200 && M.flushWithHost(60, 380, 100, 700, 24) === 60)
ok("top flare grows smoothly up to 14px", M.flareRadius(14, 20, 300, 12, 308, false) === 0 && M.flareRadius(14, 308, 300, 12, 308, false) === 14)
ok("bottom flare mirrors upward up to 14px", M.flareRadius(14, 180, 300, 12, 200, true) === 8 && M.flareRadius(14, 100, 300, 12, 400, true) === 14)

ok("sideFlares full on continuous bar", M.sideFlares(14, 100, 380, 150, 200, true, 14).left === 14)
ok("sideFlares trimmed when floating island is narrower", (() => {
    const f = M.sideFlares(14, 100, 380, 120, 486, false, 14)
    return f.left === 0 && f.right === 6
})())

ok("sideFlares marks an overhanging shoulder where the floating host is narrower", (() => {
    const f = M.sideFlares(14, 100, 380, 120, 486, false, 14)
    return f.leftShoulder && f.leftShoulder.hx === 120 && f.leftShoulder.s === 10 && f.rightShoulder === null
})())
ok("sideFlares shoulders on both sides of a small host, none on continuous bars", (() => {
    const f = M.sideFlares(14, 100, 380, 200, 300, false, 14)
    const c = M.sideFlares(14, 100, 380, 200, 300, true, 14)
    return f.left === 0 && f.right === 0 && f.leftShoulder.s === 14 && f.rightShoulder.hx === 300 && c.leftShoulder === null && c.rightShoulder === null
})())
ok("sideFlares ignores sub-2px overhang (flush edge)", M.sideFlares(14, 100, 380, 101, 479, false, 14).leftShoulder === null)
const shf = M.sideFlares(14, 100, 380, 120, 486, false, 14)
const shTop = M.panelSvg(100, 40, 380, 200, 40, 0, shf.left, shf.right, 12, false, shf)
ok("overhang shoulder steps out of the host wall: concave join then rounded top corner, stroked",
    shTop.stroke.startsWith("M120.00,30.00" + CC.arc(120, 30, 110, 40, 1, f2)) && shTop.stroke.includes(CC.arc(110, 40, 100, 50, 0, f2)), shTop.stroke)
ok("overhang fill rises behind the host to the shoulder tops (cut-away island corners show panel) and stays Z-closed", shTop.fill.includes(",30.00 Z") && !shTop.fill.includes(",38.50") && shTop.fill.endsWith(" Z"), shTop.fill)
const shBot = M.panelSvg(100, 200, 380, 200, 400, 0, shf.left, shf.right, 12, true, shf)
ok("overhang shoulder mirrors on bottom bars", shBot.stroke.startsWith("M120.00,410.00" + CC.arc(120, 410, 110, 400, 0, f2)) && shBot.fill.includes(",410.00"), shBot.stroke)
const flsh = M.sideFlares(14, 100, 380, 100.5, 479.5, false, 14, 7)
const flshSvg = M.panelSvg(100, 40, 380, 200, 40, 0, flsh.left, flsh.right, 12, false, flsh)
ok("flush rounded island corners extend vertically by hostCorner and clear left/right flare",
    flsh.left === 0 && flsh.right === 0 && flsh.leftFlush === 7 && flsh.rightFlush === 7 && M.shoulderRise(flsh) === 7
    && flshSvg.stroke.startsWith("M100.00,33.00 L100.00,40.00") && flshSvg.fill.includes(",33.00 Z"), flshSvg.stroke)
const topSvg = M.panelSvg(200, 40, 360, 280, 40, 6, 14, 14, 12, false)
const botSvg = M.panelSvg(200, 120, 360, 280, 400, 6, 14, 14, 12, true)
for (const bottom of [false, true]) {
    const path = M.panelSvg(100, 44, 300, 180, bottom ? 224 : 44, 0, 0, 0, 8, bottom, {detached:true}, true)
    const near = bottom ? "224.00" : "44.00"
    ok("borderless island closes both near corners without flares " + bottom,
        path.fill.startsWith("M108.00," + near) && path.fill.endsWith("L392.00," + near + " Z"), path.fill)
}
ok("top SVG has 6px overlap under bar and Z-closed fill", topSvg.fill.includes(",34.00") && topSvg.fill.endsWith(" Z") && !topSvg.stroke.endsWith("Z"))
ok("bottom SVG mirrors overlap below bar edge", botSvg.fill.includes(",406.00") && botSvg.fill.endsWith(" Z") && !botSvg.stroke.endsWith("Z"))

// what the pointer means (PopoutIntent.js)
const I = runInNewContext(readFileSync(join(worktreeRoot, "modules/island/PopoutIntent.js"), "utf8").replace(/^\.pragma library\s*/m, "") + "\n;({ graceMs, over, finishFirst, hover })", { Math, Number })
ok("a module has 4 px of give at both ends, and none when it is hidden", I.over(100, 40, 96) && I.over(100, 40, 144) && !I.over(100, 40, 95) && !I.over(100, 0, 100))
ok("the player's panel waits longer for the pointer", I.graceMs("player") === 700 && I.graceMs("volume") === 280)
ok("a nearly closed panel finishes first when the next one is over 40 px away, a more open one turns round", I.finishFirst(false, 0.3, 100, 400) && !I.finishFirst(false, 0.3, 100, 120)
    && !I.finishFirst(true, 0.3, 100, 400) && !I.finishFirst(false, 0.6, 100, 400))
{
    const base = { onPanel: false, onBar: true, hit: true, between: false, open: true, pinned: false, same: false, page: false, taken: false }
    const says = (more, verdict) => assert.equal(I.hover({ ...base, ...more }), verdict, JSON.stringify(more))
    says({ onPanel: true, onBar: false }, "hold"); says({ onBar: false }, "leave"); says({ hit: false }, "leave"); says({ hit: false, between: true }, "hold")
    says({ open: false }, "show"); says({ open: false, taken: true }, "leave"); says({ same: true, page: true }, "hold"); says({ page: true }, "show")
    says({}, "next"); says({ pinned: true }, "hold")
    pass++
}

// 2. Offscreen Quickshell QML compile + runtime state-machine test
const tmpDir = mkdtempSync(join(tmpdir(), "cham-x3l-test-"))
try {
    const homeDir = join(tmpDir, "home"), runDir = join(tmpDir, "run"), shellDir = join(tmpDir, "shell")
    mkdirSync(join(homeDir, ".config"), { recursive: true })
    mkdirSync(join(homeDir, ".cache"), { recursive: true })
    mkdirSync(runDir, { recursive: true })
    mkdirSync(shellDir, { recursive: true })
    for (const sub of ["services", "components", "modules", "tools", "presets"])
        symlinkSync(join(worktreeRoot, sub), join(shellDir, sub))
    const harness = join(shellDir, "shell.qml")
    writeFileSync(harness, `import QtQuick
import Quickshell
import QtTest
import qs.modules.bar as Bar
import qs.modules.island as Island
import qs.services as Services
import qs.components as Parts

ShellRoot {
    id: root
    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 1280
        implicitHeight: 600
        Item {
            id: mockBar
            anchors.fill: parent
            property string barId: "top"
            property string outputName: "TEST-1"
            property bool isBottom: false
            property bool isRuler: false
            property string shape: "full"
            property bool bezelMerged: false
            property real barSurfaceH: 38
            property string bentoView: ""
            property bool keyMode: false
            property var screen: ({ width: 1280, height: 720, name: "TEST-1", devicePixelRatio: 1 })
            property alias popouts: stage
            function sectionAt() { return "right" }
            function anySlotAt(px, py) { return px >= otherSlot.x && px <= otherSlot.x + otherSlot.width && py <= 38 }

            TestEvent { id: pointer }
            Item {      // sent off again at the very moment it lands: that must hold (the next island never opened)
                id: turned
                property real p: 1; property real v: 0; property bool again: false
                onPChanged: if (p === 0 && !again) { again = true; turn.go(1) }
                Parts.SpringTravel { id: turn; target: turned; property: "p"; velocityProperty: "v" }
            }
            Island.IslandButton {
                id: testAction
                x: 16; y: 120; text: "Test"
                property int clicks: 0
                onActivated: clicks++
            }
            Bar.Module {
                id: testMod
                bar: mockBar; moduleKey: "top.right.test"
                x: 150; y: 120; width: 40; height: 24
                Bar.BarWell { id: testWell; mod: testMod; active: true; hovered: true }
            }
            Item { id: timeMod; x: 600; y: 4; width: 80; height: 28; property var bar: mockBar; property string moduleKey: "top.center.clock"; function hostInfo() { return { T: 38, x1: 0, x2: 1280, mid: 640 } } }
            Item { id: otherSlot; x: 1020; y: 4; width: 32; height: 28 }
            Item { id: netMod; x: 1080; y: 4; width: 70; height: 28; property var bar: mockBar; property string moduleKey: "top.right.net"; function hostInfo() { return { T: 38, x1: 0, x2: 1280, mid: 1115 } } }
            Item { id: volMod; x: 1160; y: 4; width: 70; height: 28; property var bar: mockBar; property string moduleKey: "top.right.volume"; function hostInfo() { return { T: 38, x1: 0, x2: 1280, mid: 1195 } } }
            Item { id: playerMod; x: 80; y: 4; width: 120; height: 28; property var bar: mockBar; property string moduleKey: "top.left.player"; function hostInfo() { return { T: 38, x1: 0, x2: 1280, mid: 140 } } }

            Island.IslandPopupHost { id: hTime; module: timeMod; pageKey: "time"; popup: Qt.resolvedUrl("modules/island/TimePopup.qml") }
            Island.IslandPopupHost { id: hNet; module: netMod; pageKey: "net"; popup: Qt.resolvedUrl("modules/island/NetPopup.qml") }
            Island.IslandPopupHost { id: hVol; module: volMod; pageKey: "volume"; popup: Qt.resolvedUrl("modules/island/VolumePopup.qml") }
            Island.IslandPopupHost { id: hPlayer; module: playerMod; pageKey: "player"; popup: Qt.resolvedUrl("modules/island/PlayerPopup.qml") }

            Island.BarPopoutStage {
                id: stage
                bar: mockBar
                anchors.fill: parent
                z: -1                       // as in DynamicBar: the bar's own handlers come first
                Item { id: wheelTarget; property int seen: 0; x: 1000; y: 60; width: 270; height: 100; WheelHandler { onWheel: wheelTarget.seen++ } }
            }
            Bar.BarWheel { id: barWheel; bar: mockBar }
        }
    }

    function fail(msg) { console.error("ASSERT_FAIL: " + msg); Qt.exit(1) }

    Component.onCompleted: Qt.callLater(step1)
    function step1() {
        turn.go(0)
        pointer.mouseClick(testAction, 10, 10, Qt.LeftButton, Qt.NoModifier, 0)
        pointer.mouseMove(mockBar, 500, 300, 0, 0, 0)
        if (testAction.clicks !== 1 || testAction.keyFocused) fail("mouse action retained keyboard highlight")
        // Hover volume on right
        stage.trackPointer(true, Qt.point(1190, 15))
        if (stage.current !== "volume" || !stage.open) fail("hover did not open volume")
        if (stage.pinned) fail("hover must not pin")
        if (!stage.page || stage.page.implicitWidth !== 380) fail("volume page failed to size: " + (stage.page ? stage.page.implicitWidth : "null"))
        if (Services.Ui.islandPopup !== hVol.popupId) fail("Ui.islandPopup did not sync for OSD suppression")

        const state = Services.ShellState
        const saved = state.layout
        state.set("layout", "bars.top.popoutFill", "gradient")
        if (!stage.panelSpec.gradient || stage.panelSpec.start === stage.panelSpec.end) fail("bar popout gradient missing")
        state.setModule(volMod.moduleKey, "popoutFill", "solid")
        if (stage.panelSpec.mode !== "solid" || stage.panelSpec.start.a !== 1) fail("volume override ignored")
        state.setModule(volMod.moduleKey, "popoutFill", "bar")
        if (stage.panelSpec.custom) fail("explicit match bar ignored")
        state.setModule(volMod.moduleKey, "popoutFill", undefined)
        if (!stage.panelSpec.gradient) fail("reset failed to restore bar popout default")
        state.layout = saved
        const original = Services.ShellState.geometry
        Services.ShellState.geometry = Object.assign({}, original, { bars: { top: { fill: "none", border: "none" } } })
        if (!testMod.unframed || testWell.plate.a || testWell.lineWidth) fail("active bar button retained fill or border " + [testMod.unframed, testWell.frameless, testWell.plate.a, testWell.lineWidth])
        if (!stage.detached || stage.barEdge !== 42 || stage.hostCoversPanel || stage.panelSpec.start.a < 0.93) fail("borderless bar must open a detached legible panel")
        if (!stage.inPanelZone(1190, 40)) fail("crossing the detached gap must retain the panel")
        Services.ShellState.geometry = original

        // the bar's own wheel handler lets a panel have its wheel, and keeps it everywhere else
        stage.trackPointer(true, Qt.point(1190, 100))
        pointer.mouseWheel(mockBar, 1190, 100, Qt.NoButton, Qt.NoModifier, 0, -120, 0)
        if (barWheel.blocking || wheelTarget.seen !== 1) fail("the bar swallowed the wheel over an open panel: " + wheelTarget.seen)
        stage.trackPointer(true, Qt.point(1190, 15))
        if (!barWheel.blocking) fail("the bar must keep the wheel over its own strip")

        const revision = stage._hostRev
        stage.trackPointer(true, Qt.point(1191, 15))
        if (stage._hostRev !== revision) fail("moving inside one trigger refreshed panel geometry")

        // Hover near-side net -> waits for switchDelay, then switches after timer fires
        stage.trackPointer(true, Qt.point(1110, 15))
        if (stage.current !== "volume" || !stage.pending || stage.pending.name !== "net") fail("same-side switch should wait for switchDelay")
        switchWait.start()
    }
    Timer {
        id: switchWait
        interval: 120
        onTriggered: root.step2()
    }
    function step2() {
        if (stage.current !== "net" || stage.pending !== null) fail("switchDelay failed to switch to net: " + stage.current)

        // Slider busy hold prevents leave timer from closing
        const outgoing = stage.page
        stage.trackPointer(true, Qt.point(1190, 15))
        stage.show("volume", volMod, hVol, true)
        if (outgoing.enabled || !stage.page.enabled || outgoing.mine || stage.page.opacity > 0.5) fail("the page that leaves must let go of its controls, the next one comes in after it")
        stage.setBusy("volume", true)
        stage.trackPointer(false, null)
        if (!stage.open) fail("busy hold failed to keep panel open")
        stage.setBusy("volume", false)
        stage.stay()

        // An island at the other end gets the panel too: it flows there (PopoutTravel)
        stage.trackPointer(true, Qt.point(140, 15))
        if (!stage.pending || stage.pending.name !== "player") fail("an island far away must get the panel as well")

        // Click-to-pin + keyboard toggle + Escape close
        stage.trackPointer(true, Qt.point(1110, 15))
        if (!stage.pending) fail("expected pending hover before click")
        hTime.toggle()
        if (stage.pending) fail("click must cancel pending hover")
        if (stage.current !== "time" || !stage.pinned) fail("toggle failed to open & pin time")
        stage.close()
        if (stage.open || stage.pinned || Services.Ui.islandPopup !== "") fail("close failed to reset state")

        // chameleon-3un: a keyboard-opened popout closed with Escape returns the keys to its opener
        mockBar.keyMode = true
        stage.revealRaw = 0
        hTime.toggle()
        if (!stage.keyboardOpened || stage.current !== "time") fail("keyboard toggle did not mark the popout as keyboard-opened: kb=" + stage.keyboardOpened + " cur=" + stage.current + " open=" + stage.open + " ui=" + Services.Ui.islandPopup + " useStage=" + hTime.useStage)
        if (Services.Ui.barKeys !== "") fail("opening a popout must release the bar keyboard")
        mockBar.keyMode = false
        stage.escapeFromKeyboard()
        if (stage.open) fail("escape did not close the popout")
        if (Services.Ui.keyReturnItem !== timeMod || Services.Ui.keyReturnTarget !== "TEST-1") fail("escape did not queue the focus return to the opener")
        // a pointer-opened popout closed with Escape must not grab the keyboard back
        stage.revealRaw = 0
        hTime.toggle()
        Services.Ui.keyReturnItem = null
        stage.escapeFromKeyboard()
        if (Services.Ui.keyReturnItem !== null) fail("pointer-opened popout must not return keys on escape")

        // Queued open when closing from far side
        stage.revealRaw = 0.3
        stage.drawnCenter = 1195
        stage.show("player", playerMod, hPlayer, false)
        if (!stage.queued || stage.queued.name !== "player" || stage.open) fail("expected queued show while closing on far side")
        stage.revealRaw = 0
        if (!stage.open || stage.current !== "player") fail("reveal===0 failed to flush queued popout")
        stage.close()

        // Bottom bar geometry mirror check
        mockBar.isBottom = true
        stage.revealRaw = 1
        stage.show("net", netMod, hNet, true)
        if (!stage.isBottom || !(stage.outlineSvg.stroke.length > 0)) fail("bottom bar SVG failed")
        stage.close()
        rmTimer.start()
    }
    Timer { id: rmTimer; interval: 160; onTriggered: root.step3() }
    function step3() {
        if (!turned.again || !(turned.p > 0)) fail("a panel asked for while the last one lands must open: " + turned.p)
        if (Services.Ui.barKeys !== "TEST-1") fail("focus return did not hand the keys back to the bar: " + Services.Ui.barKeys)
        Services.Ui.barKeys = ""
        // ReducedMotion forces instant reveal (0ms -> reveal jumps straight to 1)
        Services.ShellState.set("theme", "reducedMotion", true)
        stage.show("volume", volMod, hVol, true)
        if (stage.reveal < 0.98) fail("reducedMotion did not snap reveal to 1 immediately: " + stage.reveal)
        stage.close()
        if (stage.reveal > 0.02) fail("reducedMotion did not snap reveal to 0 on close: " + stage.reveal)
        Services.ShellState.set("theme", "reducedMotion", false)

        // Compile checks on non-PanelWindow QML components
        for (const p of [
            "modules/BentoControlCenter.qml",
            "modules/island/BarPopoutStage.qml",
            "modules/island/BarPopoutPage.qml",
            "modules/island/IslandPopupHost.qml",
            "modules/island/TimeBody.qml",
            "modules/island/VolumeBody.qml",
            "modules/island/NetBody.qml",
            "modules/island/PlayerBody.qml",
            "modules/island/TimePopup.qml",
            "modules/island/VolumePopup.qml",
            "modules/island/NetPopup.qml",
            "modules/island/PlayerPopup.qml",
            "modules/bar/ClockModule.qml",
            "modules/bar/VolumeModule.qml",
            "modules/bar/NetModule.qml",
            "modules/bar/PlayerModule.qml"
        ]) {
            const c = Qt.createComponent(Qt.resolvedUrl(p), Component.PreferSynchronous)
            if (c.status === Component.Error) fail("component compile error in " + p + ": " + c.errorString())
        }
        compileSettle.start()
    }
    Timer {
        id: compileSettle
        interval: 300
        onTriggered: { console.log("X3L_OFFSCREEN_PASS"); Qt.quit() }
    }
}
`)
    const res = spawnSync("quickshell", ["-p", shellDir], {
        env: Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", WAYLAND_DISPLAY: "", HOME: homeDir, XDG_RUNTIME_DIR: runDir }),
        encoding: "utf8",
        timeout: 15000
    })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const warnLines = out.split(/\r?\n/).filter(l => /WARN|ERROR|ASSERT_FAIL|ReferenceError|TypeError|Binding loop/i.test(l)
        && !isNoDesktopWarning(l)
        && !/pipewire/i.test(l)
        && !/Unable to assign \[undefined\]/.test(l)
        // Isolated headless runs do not have a writable Quickshell IPC socket or session DBus.
        && !/quickshell\.ipc: Failed to start IPC server on path/.test(l)
        && !/quickshell\.service\.mpris\.watcher: Could not connect to DBus/.test(l)
        // run beside a live shell (a developer's desktop): the session's notification server is already taken
        && !/quickshell\.service\.notifications\b.*(Could not register notification server|Registration will be attempted again)/.test(l)
        && !/This plugin does not support setting window masks/.test(l)
        // Offscreen component-create teardown emits this after the stage checks above pass.
        && !/QQmlExpression: Attempted to evaluate an expression in an invalid context/.test(l))
    ok("offscreen quickshell runtime exited 0 and printed X3L_OFFSCREEN_PASS", res.status === 0 && out.includes("X3L_OFFSCREEN_PASS"), { status: res.status, out: out })
    ok("zero unexpected QML/binding warnings during offscreen run", warnLines.length === 0, warnLines)

    // 3. Static wiring & PanelWindow verification (DynamicBar / SideRailBar / consumers)
    const dySrc = readFileSync(join(worktreeRoot, "modules/DynamicBar.qml"), "utf8")
    const srSrc = readFileSync(join(worktreeRoot, "modules/SideRailBar.qml"), "utf8")
    const bccSrc = readFileSync(join(worktreeRoot, "modules/BentoControlCenter.qml"), "utf8")
    ok("DynamicBar exposes barSurfaceH + popoutStageH without altering exclusiveZone",
        dySrc.includes("readonly property real barSurfaceH:") && dySrc.includes("readonly property real popoutStageH:") && dySrc.includes("implicitHeight: barSurfaceH + popoutStageH"))
    ok("DynamicBar mounts BarPopoutStage behind bar with HoverHandler, normalMask hitbox, OnDemand focus & HyprlandFocusGrab",
        dySrc.includes("BarPopoutStage { id: barPopouts;") && dySrc.includes("HoverHandler {") && dySrc.includes("barPopouts.hitbox") && dySrc.includes("WlrKeyboardFocus.OnDemand") && dySrc.includes("barPopouts.pinned"))
    ok("BentoControlCenter reads barSurfaceH instead of full popoutStageH height",
        bccSrc.includes("barSurfaceH"))
    // WS5 live walk: a PanelWindow is not the QQuickWindow its items report in Window.window, so comparing the two
    // never matched and Escape returned keys to the first module instead of the opener
    ok("DynamicBar focus return compares against the bar's QQuickWindow (contentItem.Window.window)",
        dySrc.includes("back.Window.window === win.contentItem.Window.window") && !/back\.Window\.window === win\)/.test(dySrc))
    const stSrc = readFileSync(join(worktreeRoot, "modules/island/BarPopoutStage.qml"), "utf8")
    const ipSrc = readFileSync(join(worktreeRoot, "modules/island/IslandPopup.qml"), "utf8")
    const smSrc = readFileSync(join(worktreeRoot, "modules/island/BarPopoutSeam.qml"), "utf8")
    const olSrc = readFileSync(join(worktreeRoot, "modules/island/BarPopoutOutline.qml"), "utf8")
    const gcSrc = readFileSync(join(worktreeRoot, "modules/island/PopoutGrowClip.qml"), "utf8")
    ok("stage mounts the seam (BarPopoutSeam) over the bar",
        stSrc.includes("BarPopoutSeam { id: seam; popouts: root; panel: grow"))
    ok("seam repaints the panel outline in a clipped band (no rectangular ears) for continuous hosts and floating islands",
        smSrc.includes("visible: p.reveal > 0 && panel.width > 0 && (p.hostCoversPanel || (islandMode && !p.isBottom") && /clip: true[\s\S]*seam\.panel\.svg\.fill[\s\S]*seam\.panel\.svg\.stroke/.test(smSrc))
    ok("seam lifts the bar's double-bevel inner line out of the mouth and runs the panel's inner line up to it",
        smSrc.includes("seam.p.barBevel") && smSrc.includes("innerInset: seam.p.barBevel") && olSrc.includes("innerInset: popouts.barBevel"))
    ok("seam follows the stage pop / zoom Scale", /M\.revealScale\(seam\.p\.reveal/.test(smSrc))
    // a module over a notch bay that holds modules (a dock) opens on click, never on hover
    const dockBay = [{ edge: "bottom", pos: 0.5, width: 300, depth: 32, modules: ["pinned"] }], bareBay = [{ edge: "bottom", pos: 0.5, width: 300, depth: 12 }]
    ok("notchAt marks a bay holding modules as docked", M.notchAt(dockBay, 0, 1920, 960).docked === true && M.notchAt(bareBay, 0, 1920, 960).docked === false)
    ok("hover opens off-notch and over a bare notch", M.hoverOpens(null) && M.hoverOpens(M.notchAt(bareBay, 0, 1920, 960)))
    ok("hover does not open over a docked bay", !M.hoverOpens(M.notchAt(dockBay, 0, 1920, 960)))
    ok("stage gates hover triggers through hoverOpens", /M\.hoverOpens\(notchFor\(/.test(stSrc))
    ok("stage reveal runs on a spring, not a Bezier NumberAnimation", /SpringTravel \{ id: revealAnim; target: root; property: "revealRaw"/.test(stSrc) && !/NumberAnimation \{ id: revealAnim/.test(stSrc) && stSrc.includes("revealAnim.go(open ? 1 : 0)"))
    const pgSrc = readFileSync(join(worktreeRoot, "modules/island/BarPopoutPage.qml"), "utf8")
    const bwSrc = readFileSync(join(worktreeRoot, "modules/bar/BarWheel.qml"), "utf8")
    ok("popout pages stay warm once prepared, and a trigger hover prepares them", /active: page\.prepared \|\|/.test(pgSrc) && /pages\.pageFor\(under\.name\)/.test(stSrc) && /warm\.prepared = true/.test(stSrc))
    ok("bar wheel leaves module spots and the space past the bar strip alone", /anySlotAt\(p\.x, p\.y\)/.test(bwSrc) && /inStrip/.test(bwSrc) && /wheelLevels"\) !== false/.test(bwSrc))
    ok("slide pushes the panel out from behind the bar, mirrored on bottom bars", /PopoutGrowClip \{[\s\S]{0,160}slide: grow\.hidden/.test(stSrc) && /y: clipBox\.slide - clipBox\.y/.test(gcSrc) && !stSrc.includes("unrolled"))
    ok("panel is a FocusScope with Tab / Shift+Tab trapped while pinned and first-control focus on keyboard open",
        /FocusScope \{\s*id: panel\b/.test(stSrc) && stSrc.includes('sequences: ["Tab"]') && stSrc.includes('sequences: ["Backtab", "Shift+Tab"]') && stSrc.includes("keyboardOpened ? focusables()[0]"))
    ok("stage and IslandPopup share one popup fill (Theme.barPopoutFill)",
        [stSrc, ipSrc].every(s => s.includes("Theme.barPopoutFill(bar, ")))
    ok("SideRailBar does not mount BarPopoutStage (keeps standalone IslandPopup)", !srSrc.includes("BarPopoutStage") && !srSrc.includes("popoutStageH"))
} finally {
    rmSync(tmpDir, { recursive: true, force: true })
}

console.log(`bar-popouts-check: ${pass}/${pass} checks passed`)
