#!/usr/bin/env node
// liquid-glass-check — verifies chameleon-vzd (liquid-glass refraction, prism echo/glint,
// caustic droplet bevel, LiquidSpan, AdaptiveContainer limits, build-shaders --check, and offscreen QML runtime).
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { isNoDesktopWarning, skip } from "./check-env.mjs"

const worktreeRoot = new URL("..", import.meta.url).pathname.replace(/\/$/, "")
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// 1. QSB binary verification
const qsb = spawnSync(join(worktreeRoot, "tools/build-shaders.sh"), ["--check"], { encoding: "utf8" })
const noQsb = qsb.status === 3   // build-shaders.sh: qsb is not installed
if (!noQsb) ok("tools/build-shaders.sh --check: every committed .qsb matches its source", qsb.status === 0, qsb.stdout + qsb.stderr)

// 2. Ceilings & policy checks
const acLines = readFileSync(join(worktreeRoot, "components/AdaptiveContainer.qml"), "utf8").split(/\r?\n/).length - 1
ok("AdaptiveContainer.qml stays <= 250 lines (" + acLines + ")", acLines <= 250, acLines)
for (const rel of ["components/GlassRefraction.qml", "components/LiquidSpan.qml", "components/PrismRim.qml", "components/DropletBevel.qml"]) {
    const src = readFileSync(join(worktreeRoot, rel), "utf8")
    ok(rel + " uses zero hardcoded hex, literal font.pixelSize, or sh -c",
        !/#[0-9A-Fa-f]{3,8}|font\.pixelSize:\s*[0-9]+|sh\s+-c/.test(src))
}

// 3. Offscreen Quickshell QML compile + runtime check
const tmpDir = mkdtempSync(join(tmpdir(), "cham-vzd-test-"))
try {
    const homeDir = join(tmpDir, "home"), runDir = join(tmpDir, "run"), shellDir = join(tmpDir, "shell")
    mkdirSync(join(homeDir, ".config"), { recursive: true })
    mkdirSync(join(homeDir, ".cache"), { recursive: true })
    mkdirSync(runDir, { recursive: true })
    mkdirSync(shellDir, { recursive: true })
    for (const sub of ["services", "components", "modules", "tools", "presets"])
        symlinkSync(join(worktreeRoot, sub), join(shellDir, sub))

    // Minimal valid 1x1 PNG to test real image load inside GlassRefraction
    const pngPath = join(tmpDir, "wall.png")
    writeFileSync(pngPath, Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==", "base64"))

    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.services.hypr as Bridge
import qs.modules.bento as Bento
import qs.modules.bento.cards as BentoCards

ShellRoot {
    id: root
    Bridge.GlassProbe { id: probe; active: false; client: ({ address: "mock", floating: true }) }
    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 640
        implicitHeight: 360
        property real childClicks: 0
        property bool glassOn: true
        readonly property var mockScreen: ({ width: 1920, height: 1080, name: "TEST-1", devicePixelRatio: 1 })

        AdaptiveContainer {
            id: box
            x: 40; y: 40; width: 320; height: 80
            radius: 16
            fillMode: "glass"
            panelOpacity: 0.72
            prismRim: win.glassOn
            prismBevel: win.glassOn
            glassRefract: win.glassOn
            refractScreen: win.mockScreen
            prismGlint: 0.45

            MouseArea {
                anchors.fill: parent
                onClicked: win.childClicks++
            }
        }

        LiquidSpan {
            id: span
            from: 100; to: 140
        }

        GlassRefraction {
            id: hiddenRefr
            target: box
            screen: win.mockScreen
            visible: false
        }
    }

    function fail(msg) { console.error("ASSERT_FAIL: " + msg); Qt.exit(1) }

    Component.onCompleted: Qt.callLater(verify)
    function verify() {
        WallpaperService.current = "${pngPath}"
        if (Light.users !== 2) fail("expected Light.users === 2 for PrismRim + DropletBevel, got " + Light.users)

        box.optics = "liquid"
        box.borderMode = "none"
        if (!box.liquid || box.edged || Light.users !== 0) fail("borderless lens retained a rim or bevel")
        probe.active = true
        probe.accept(JSON.stringify({ address: "mock", at: [10, 20], size: [80, 60] }))
        if (!probe.position || probe.position.x !== 50 || probe.position.y !== 50) fail("incorrect glass origin")
        probe.accept(JSON.stringify({ address: "mock", at: [90, 30], size: [80, 60] }))
        if (!probe.moving || probe.position.x !== 130 || probe.position.y !== 60) fail("drag did not move reflection")
        probe.active = false
        if (probe.position || probe.moving) fail("glass probe did not release")
        if (Light.lenses < 1) fail("borderless lens lost window tracking")
        box.borderMode = "hairline"; box.borderSize = 0
        if (box.edged || Light.users !== 0) fail("zero-width border retained a rim or bevel")
        box.borderSize = 1
        if (!box.edged || Light.users !== 2) fail("restoring the border did not restore the prism")
        // Check chamfer mode + pill clamp + LiquidSpan forward/backward direction
        box.chamfer = 12; box.radius = 0
        span.from = 200; span.to = 240
        if (!span._forward) fail("expected LiquidSpan _forward === true when moving right")
        span.from = 20; span.to = 50
        if (span._forward) fail("expected LiquidSpan _forward === false when moving left")

        // a hidden refraction surface asks for no wallpaper (wallpaper mode only since the screen-capture branch went)
        if (hiddenRefr.wanted || hiddenRefr.wallPath !== "") fail("expected hidden GlassRefraction to want nothing")

        // Verify Light.users releases completely when glass toggles off
        win.glassOn = false
        box.prismRim = false
        box.prismBevel = false
        box.glassRefract = false
        if (Light.users !== 0) fail("Light.users leak after disabling glass: " + Light.users)

        // ReducedMotion check
        ShellState.set("theme", "reducedMotion", true)
        if (Light.lenses !== 0) fail("reduced motion retained tracking")
        if (!Theme.reducedMotion) fail("Theme.reducedMotion failed")
        ShellState.set("theme", "reducedMotion", false)

        // Compile checks on non-PanelWindow components/hosts
        for (const p of [
            "components/GlassRefraction.qml",
            "components/LiquidSpan.qml",
            "components/PrismRim.qml",
            "components/DropletBevel.qml",
            "components/AdaptiveContainer.qml",
            "modules/bento/BentoSlab.qml"
        ]) {
            const c = Qt.createComponent(Qt.resolvedUrl(p))
            if (c.status === Component.Error) fail("component error in " + p + ": " + c.errorString())
            c.destroy()
        }
        console.log("VZD_OFFSCREEN_PASS")
        Qt.quit()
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
        && !/This plugin does not support setting window masks/.test(l)
        && !/Unable to find hyprland socket/.test(l))
    ok("offscreen quickshell runtime exited 0 and printed VZD_OFFSCREEN_PASS", res.status === 0 && out.includes("VZD_OFFSCREEN_PASS"), out)
    ok("zero QML/shader/binding warnings during offscreen run", warnLines.length === 0, warnLines)
} finally {
    rmSync(tmpDir, { recursive: true, force: true })
}

console.log(`liquid-glass-check: ${pass}/${pass} checks passed`)
if (noQsb) skip("shader freshness: needs qsb (qt6-shadertools), which is not installed; the other cases passed")
