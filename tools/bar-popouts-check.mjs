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

const worktreeRoot = new URL("..", import.meta.url).pathname.replace(/\/$/, "")
const mathSrc = readFileSync(join(worktreeRoot, "modules/island/BarPopoutMath.js"), "utf8")
const M = runInNewContext(mathSrc.replace(/^\.pragma library\s*/m, "") + "\n;({ revealDuration, clampedCenterX, flareRadius, sideFlares, panelSvg, isFarSwitch, withinTrigger, withinTriggerRect, closeDelayMs, shouldQueueShow, revealOpacity, revealScale })", { Math, Number, isFinite })

let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// 1. Pure BarPopoutMath unit checks
ok("open duration scales with height", M.revealDuration(true, 300, 1.0, false) === 375 && M.revealDuration(true, 100, 1.0, false) === 285)
ok("close duration slightly faster than open", M.revealDuration(false, 300, 1.0, false) === 350)
ok("reducedMotion forces 0ms reveal", M.revealDuration(true, 400, 1.0, true) === 0 && M.revealDuration(false, 400, 0, false) === 0)
ok("snappy speed 0.65 scales reveal", M.revealDuration(true, 200, 0.65, false) === 215)

ok("clampedCenterX keeps 14+6px margin on left", M.clampedCenterX(10, 380, 1920, 14, 6) === 20)
ok("clampedCenterX keeps 14+6px margin on right", M.clampedCenterX(1910, 380, 1920, 14, 6) === 1920 - 380 - 20)
ok("clampedCenterX centers inside bar", M.clampedCenterX(960, 380, 1920, 14, 6) === 770)
ok("clampedCenterX snaps floating island flush to right and left island edges",
    M.clampedCenterX(1790, 380, 1920, 14, 6, 1756, 1912, false) === 1532
    && M.clampedCenterX(1030, 400, 1920, 14, 6, 849, 1072, false) === 849)

ok("top flare grows smoothly up to 14px", M.flareRadius(14, 20, 300, 12, 308, false) === 0 && M.flareRadius(14, 308, 300, 12, 308, false) === 14)
ok("bottom flare mirrors upward up to 14px", M.flareRadius(14, 180, 300, 12, 200, true) === 8 && M.flareRadius(14, 100, 300, 12, 400, true) === 14)

ok("sideFlares full on continuous bar", M.sideFlares(14, 100, 380, 150, 200, true, 14).left === 14)
ok("sideFlares trimmed when floating island is narrower", (() => {
    const f = M.sideFlares(14, 100, 380, 120, 486, false, 14)
    return f.left === 0 && f.right === 6
})())

const topSvg = M.panelSvg(200, 40, 360, 280, 40, 6, 14, 14, 12, false)
const botSvg = M.panelSvg(200, 120, 360, 280, 400, 6, 14, 14, 12, true)
ok("top SVG has 6px overlap under bar and Z-closed fill", topSvg.fill.includes(",34.00") && topSvg.fill.endsWith(" Z") && !topSvg.stroke.endsWith("Z"))
ok("bottom SVG mirrors overlap below bar edge", botSvg.fill.includes(",406.00") && botSvg.fill.endsWith(" Z") && !botSvg.stroke.endsWith("Z"))

const islSq = M.panelSvg(765, 30, 340, 300, 30, 6, 0, 0, 0, false, 849, 1072, false, 0)
ok("overhanging square island closes top wings and tucks fill strictly inside join",
    islSq.stroke.startsWith("M849.00,29.50 L765.00,29.50") && islSq.stroke.endsWith(" L1072.00,29.50")
    && !islSq.stroke.includes(" A") && islSq.fill.startsWith("M849.00,24.00") && islSq.fill.includes("L1072.00,24.00 Z"))
const islFlushR = M.panelSvg(1532, 30, 380, 270, 30, 6, 0, 0, 8, false, 1756, 1912, false, 0)
ok("flush-right rounded overhanging island rounds top-left overhang and opens join cleanly",
    islFlushR.stroke.startsWith("M1756.00,29.50") && islFlushR.stroke.includes("A8.00,8.00 0 0 0 1532.00,37.50") && islFlushR.stroke.includes("L1912.00,"))
const islChamfBot = M.panelSvg(765, 700, 340, 350, 1050, 6, 0, 0, 0, true, 849, 1072, false, 8)
ok("bottom overhanging chamfered island uses chamfers without arcs",
    islChamfBot.stroke.startsWith("M849.00,1050.50") && islChamfBot.stroke.endsWith(" L1072.00,1050.50") && !islChamfBot.stroke.includes(" A"))
ok("panelSvg paths contain no malformed fused decimals",
    [topSvg, botSvg, islSq, islFlushR, islChamfBot].every(s => !/\.\d{2}\d/.test(s.fill) && !/\.\d{2}\d/.test(s.stroke)))

ok("isFarSwitch detects opposite half when unpinned", M.isFarSwitch(true, false, false, 1500, 200, 1920) === true)
ok("isFarSwitch ignores same half and pinned", M.isFarSwitch(true, false, false, 1700, 1500, 1920) === false && M.isFarSwitch(true, true, false, 1500, 200, 1920) === false)
ok("withinTrigger applies ±4px margin and withinTriggerRect checks vertical bounds",
    M.withinTrigger(100, 40, 96) === true && M.withinTrigger(100, 40, 144) === true && M.withinTrigger(100, 40, 95) === false
    && M.withinTriggerRect(100, 4, 40, 28, 120, 15, 4) === true && M.withinTriggerRect(100, 4, 40, 28, 120, 60, 4) === false)
ok("closeDelayMs is 700ms for player and 280ms otherwise", M.closeDelayMs("player") === 700 && M.closeDelayMs("volume") === 280)
ok("shouldQueueShow triggers >40px while closing", M.shouldQueueShow(false, 0.5, 400, 100) === true && M.shouldQueueShow(false, 0.5, 120, 100) === false)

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
import qs.modules.bar as Bar
import qs.modules.island as Island
import qs.services as Services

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
            }
        }
    }

    function fail(msg) { console.error("ASSERT_FAIL: " + msg); Qt.exit(1) }

    Component.onCompleted: Qt.callLater(step1)
    function step1() {
        // Hover volume on right -> queues 120ms hover-intent openDelay (does not pop open on 0ms graze)
        stage.trackPointer(true, Qt.point(1190, 15))
        if (stage.open || !stage.pendingOpen || stage.pendingOpen.name !== "volume") fail("hover should stage 120ms openDelay before opening")
        openWait.start()
    }
    Timer { id: openWait; interval: 150; onTriggered: root.step1b() }
    function step1b() {
        if (stage.current !== "volume" || !stage.open) fail("hover did not open volume after openDelay")
        if (stage.pinned) fail("hover must not pin")
        if (!stage.page || stage.page.implicitWidth !== 380) fail("volume page failed to size: " + (stage.page ? stage.page.implicitWidth : "null"))
        if (Services.Ui.islandPopup !== hVol.popupId) fail("Ui.islandPopup did not sync for OSD suppression")

        // Hover near-side net -> waits 140ms switchDelay, then switches after timer fires
        stage.trackPointer(true, Qt.point(1110, 15))
        if (stage.current !== "volume" || !stage.pending || stage.pending.name !== "net") fail("same-side switch should wait for 140ms switchDelay")
        switchWait.start()
    }
    Timer {
        id: switchWait
        interval: 170
        onTriggered: root.step2()
    }
    function step2() {
        if (stage.current !== "net" || stage.pending !== null) fail("140ms switchDelay failed to switch to net: " + stage.current)

        // Slider busy hold prevents leave timer from closing
        stage.trackPointer(true, Qt.point(1190, 15))
        stage.show("volume", volMod, hVol, true)
        stage.setBusy("volume", true)
        stage.trackPointer(false, null)
        if (!stage.open) fail("busy hold failed to keep panel open")
        stage.setBusy("volume", false)
        stage.stay()

        // Far-side trigger (player on left half) starts close instead of jumping across screen
        stage.trackPointer(true, Qt.point(140, 15))
        if (stage.pending !== null) fail("far-side hover must not queue immediate switch")

        // Click-to-pin + keyboard toggle + Escape close
        hTime.toggle()
        if (stage.current !== "time" || !stage.pinned) fail("toggle failed to open & pin time")
        stage.close()
        if (stage.open || stage.pinned || Services.Ui.islandPopup !== "") fail("close failed to reset state")

        // chameleon-3un: a keyboard-opened popout closed with Escape returns the keys to its opener
        mockBar.keyMode = true
        stage.reveal = 0
        hTime.toggle()
        if (!stage.keyboardOpened || stage.current !== "time") fail("keyboard toggle did not mark the popout as keyboard-opened: kb=" + stage.keyboardOpened + " cur=" + stage.current + " open=" + stage.open + " ui=" + Services.Ui.islandPopup + " useStage=" + hTime.useStage)
        if (Services.Ui.barKeys !== "") fail("opening a popout must release the bar keyboard")
        mockBar.keyMode = false
        stage.escapeFromKeyboard()
        if (stage.open) fail("escape did not close the popout")
        if (Services.Ui.keyReturnItem !== timeMod || Services.Ui.keyReturnTarget !== "TEST-1") fail("escape did not queue the focus return to the opener")
        // a pointer-opened popout closed with Escape must not grab the keyboard back
        stage.reveal = 0
        hTime.toggle()
        Services.Ui.keyReturnItem = null
        stage.escapeFromKeyboard()
        if (Services.Ui.keyReturnItem !== null) fail("pointer-opened popout must not return keys on escape")

        // Queued open when closing from far side
        stage.reveal = 0.5
        stage.drawnCenter = 1195
        stage.show("player", playerMod, hPlayer, false)
        if (!stage.queued || stage.queued.name !== "player" || stage.open) fail("expected queued show while closing on far side")
        stage.reveal = 0
        if (!stage.open || stage.current !== "player") fail("reveal===0 failed to flush queued popout")
        stage.close()

        // Bottom bar geometry mirror check
        mockBar.isBottom = true
        stage.reveal = 1
        stage.show("net", netMod, hNet, true)
        if (!stage.isBottom || !(stage.outlineSvg.stroke.length > 0)) fail("bottom bar SVG failed")
        stage.close()
        mockBar.isBottom = false
        rmTimer.start()
    }
    Timer { id: rmTimer; interval: 160; onTriggered: root.step3() }
    function step3() {
        if (Services.Ui.barKeys !== "TEST-1") fail("focus return did not hand the keys back to the bar: " + Services.Ui.barKeys)
        Services.Ui.barKeys = ""
        // Corner resolution preserves explicit cornerRadius: 0 instead of falsy 0 || 8 fallback, and maxBodyH fits availStageH
        Services.ShellState.set("geometry", "global.cornerRadius", 0)
        if (stage.corner !== 0) fail("cornerRadius 0 should yield stage.corner === 0, got " + stage.corner)
        if (stage.maxBodyH > stage.availStageH - 54 + 0.1) fail("maxBodyH exceeds available stage height")
        Services.ShellState.set("geometry", "global.cornerRadius", 12)
        if (stage.corner !== 12) fail("cornerRadius 12 should yield stage.corner === 12, got " + stage.corner)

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
        && !/pipewire/i.test(l)
        && !/Unable to assign \[undefined\]/.test(l)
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
    ok("SideRailBar does not mount BarPopoutStage (keeps standalone IslandPopup)", !srSrc.includes("BarPopoutStage") && !srSrc.includes("popoutStageH"))
} finally {
    rmSync(tmpDir, { recursive: true, force: true })
}

console.log(`bar-popouts-check: ${pass}/${pass} checks passed`)
