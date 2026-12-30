#!/usr/bin/env node
// bar-presets-check — validates the 8 bar presets, LineIcon coverage,
// AdaptiveContainer island radius clamp, and offscreen FloatingWindow mount of all upgraded bar modules.
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, name, extra) => {
    if (cond) console.log("PASS " + name)
    else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra))) }
}

// 1. Preset matrix checks across every preset file
const files = readdirSync(join(root, "presets")).filter(f => f.endsWith(".json")).sort()
ok(files.length === 8, "8 preset JSON files exist", files.length)

const signatures = new Set()
for (const f of files) {
    const p = JSON.parse(readFileSync(join(root, "presets", f), "utf8"))
    const top = p.layout?.bars?.top || {}
    const bot = p.layout?.bars?.bottom || {}
    const g = p.geometry?.global || {}
    const ov = p.layout?.moduleOverrides || {}
    const themed = (p.layout?.barStyle || "classic") !== "classic"   // a look that draws its own bar
    if (themed) ok(top.enabled === false && p.theme?.lockPalette === true, f + " themed: classic top bar off, palette locked")
    else {
        const main = [top, bot].find(b => b.enabled !== false && b.mode !== "off") || top      // the bar this look is about
        const tall = main.height + Math.max(0, ...(main.notches || []).map(n => n.modules?.length ? n.depth : 0))
        ok(main.height <= 40 && tall >= 28 && tall <= 72, f + " bar at most 40 px, 28..72 with its notches", tall)
        // the Control Center's button is on a bar that is on, in a notch, on a rolling face, in a corner, or a word of the sentence
        const on = Object.values(p.layout?.bars || {}).filter(b => b.enabled !== false && b.mode !== "off")
        const doors = on.flatMap(b => [b.left, b.center, b.right, b.top, b.bottom, ...(b.notches || []).map(n => n.modules), ...(b.prism?.enabled ? b.prism.faces.map(x => x.keys) : [])]).concat(Object.values(p.layout?.corners || {}))
        ok(doors.some(l => (l || []).includes("bento") || (l || []).includes("sentence")), f + " has the Control Center's button")
    }
    ok(!("decals" in (p.geometry || {})), f + " has zero decals block")

    const sig = JSON.stringify([
        top.enabled !== false,
        ["left", "right"].filter(r => p.layout?.bars?.[r]?.enabled === true).join("+"),
        top.shape || "islands",
        top.attach || (top.shape === "full" ? "flush" : "floating"),
        top.height,
        g.cornerRadius || 0,
        g.chamferSize || 0,
        g.border || "hairline",
        g.fill || "solid",
        (top.notches || []).length,
        Boolean(bot.enabled),
        ov["top.left.workspaces"]?.workspaceStyle || "",
        (p.geometry?.bezel?.width || 0) > 0,
        p.layout?.barStyle || "classic"
    ])
    signatures.add(sig)
}
ok(signatures.size === files.length, "all " + files.length + " presets have distinct bar signatures", signatures.size)

// 2. LineIcon & AdaptiveContainer contract checks
const lineIconSrc = readFileSync(join(root, "components", "LineIcon.qml"), "utf8")
const requiredIcons = ["region", "panels", "apps", "bento", "lens", "wifi", "vol", "volMute", "wave", "bell", "gear", "clock", "power", "note", "record", "tray", "bars", "camera", "download", "book", "stash", "agents", "chevron", "close", "plus", "minus", "dots"]
const missingIcons = requiredIcons.filter(k => !new RegExp(`\\b${k}:\\s*"`).test(lineIconSrc))
ok(missingIcons.length === 0, "LineIcon defines all " + requiredIcons.length + " icons", missingIcons)

const containerSrc = readFileSync(join(root, "components", "AdaptiveContainer.qml"), "utf8")
ok(/chassisProfile\s*===\s*"island"\s*\?\s*Math\.min\(14,\s*radius\)/.test(containerSrc), "AdaptiveContainer island clamp relaxed to 14")

const layoutStateSrc = readFileSync(join(root, "services", "state", "LayoutState.qml"), "utf8")
ok(/\bmoduleOverrides:\s*\{\}/.test(layoutStateSrc), "LayoutState defaults keep moduleOverrides empty")

const geomObj = {}
vm.runInNewContext(readFileSync(join(root, "components", "Geometry.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(geomObj, { path })", { geomObj, Math, Object, Number, Array })
const concaveTop = geomObj.path(1440, 32, { notches: [{ edge: "bottom", pos: 0.5, width: 300, depth: 12, slope: 22, curve: "concave" }] })
ok(/^M .* C .* Z$/.test(concaveTop) && !/NaN/.test(concaveTop), "Geometry.path emits cubic Bézier concave notch on top bar", concaveTop.slice(0, 120))
const concaveBot = geomObj.path(1440, 30, { edge: "bottom", notches: [{ edge: "bottom", pos: 0.5, width: 300, depth: 12, slope: 22, curve: "concave" }] })
ok(/^M .* C .* Z$/.test(concaveBot) && !/NaN/.test(concaveBot), "Geometry.path emits mirrored concave notch on bottom bar", concaveBot.slice(0, 120))

// 3. Offscreen Quickshell smoke test mounting LineIcon + all upgraded bar modules + BarRulerOverlay
const dir = mkdtempSync(join(tmpdir(), "bar-presets-smoke-"))
try {
    const shellDir = join(dir, "shell")
    const runtimeDir = join(dir, "runtime")
    const stateDir = join(dir, "state")
    const fs = await import("node:fs")
    fs.mkdirSync(shellDir, { recursive: true })
    fs.mkdirSync(runtimeDir, { recursive: true })
    fs.mkdirSync(stateDir, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) {
        symlinkSync(join(root, sub), join(shellDir, sub))
    }

    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.modules.bar

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    FloatingWindow {
        id: win
        implicitWidth: 960
        implicitHeight: 96
        visible: true

        QtObject {
            id: stubBar
            property var screen: null
            property string barId: "top"
            property bool isBottom: false
            property string shape: "islands"
            property string frameMode: "none"
            property bool isRuler: false
            property bool compactPressure: false
            property string bentoView: ""
            property real bentoAnchorX: 480
            property real barH: 34
            property real width: 1200
            property real height: 48
            property var cfg: ({ center: ["bento", "clock"] })
            signal settingsRequested()
            function toggleBento(v) { bentoView = bentoView ? "" : (v || "home") }
            function openBento(v) { bentoView = v || "home" }
        }

        AdaptiveContainer {
            id: barBox
            chassisProfile: "island"
            barId: "top"
            width: 1180; height: 34
            anchors.centerIn: parent

            Row {
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: ["region", "panels", "apps", "bento", "lens", "wifi", "vol", "volMute", "wave", "bell", "gear", "clock", "power", "note", "record", "tray", "bars", "camera", "download", "book", "stash", "agents", "chevron", "close", "plus", "minus", "dots"]
                    LineIcon {
                        required property string modelData
                        name: modelData
                        width: 13; height: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                WorkspacesModule { id: wsMod; bar: stubBar; moduleKey: "top.left.workspaces"; anchors.verticalCenter: parent.verticalCenter }
                BentoModule { id: bentoMod; bar: stubBar; moduleKey: "top.center.bento"; density: "full"; anchors.verticalCenter: parent.verticalCenter }
                ClockModule { id: clockMod; bar: stubBar; moduleKey: "top.center.clock"; anchors.verticalCenter: parent.verticalCenter }
                NetModule { id: netMod; bar: stubBar; moduleKey: "top.right.net"; density: "full"; anchors.verticalCenter: parent.verticalCenter }
                VolumeModule { id: volMod; bar: stubBar; moduleKey: "top.right.volume"; anchors.verticalCenter: parent.verticalCenter }
                NotificationsModule { id: ntfMod; bar: stubBar; moduleKey: "top.right.notifications"; anchors.verticalCenter: parent.verticalCenter }
                TrayModule { id: trayMod; bar: stubBar; moduleKey: "top.right.tray"; anchors.verticalCenter: parent.verticalCenter }
                VisualizerModule { id: visMod; bar: stubBar; moduleKey: "top.center.visualizer"; anchors.verticalCenter: parent.verticalCenter }
                SettingsModule { id: cfgMod; bar: stubBar; moduleKey: "top.right.settings"; anchors.verticalCenter: parent.verticalCenter }
                PinnedAppsModule { id: pinMod; bar: stubBar; moduleKey: "top.left.pinned"; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        BarRulerOverlay { id: rulerMod; barWin: stubBar; anchors.bottom: parent.bottom }

        Timer {
            interval: 600
            running: true
            onTriggered: {
                if (bentoMod.implicitHeight !== 24) { root.fail("bento height=" + bentoMod.implicitHeight); return }
                if (netMod.implicitHeight !== 24) { root.fail("net height=" + netMod.implicitHeight); return }
                if (volMod.implicitHeight !== 24) { root.fail("vol height=" + volMod.implicitHeight); return }
                if (ntfMod.implicitHeight !== 24) { root.fail("ntf height=" + ntfMod.implicitHeight); return }
                if (trayMod.implicitHeight !== 24) { root.fail("tray height=" + trayMod.implicitHeight); return }
                if (visMod.implicitHeight !== 24) { root.fail("vis height=" + visMod.implicitHeight); return }
                if (cfgMod.implicitWidth !== 24 || cfgMod.implicitHeight !== 24) { root.fail("cfg size=" + cfgMod.implicitWidth + "x" + cfgMod.implicitHeight); return }
                if (clockMod.implicitHeight !== 24) { root.fail("clock height=" + clockMod.implicitHeight); return }
                if (clockMod.implicitWidth <= 0) { root.fail("clock width=" + clockMod.implicitWidth); return }
                if (pinMod.implicitHeight !== 24) { root.fail("pinned height=" + pinMod.implicitHeight); return }
                if (pinMod.implicitWidth <= 0) { root.fail("pinned width=" + pinMod.implicitWidth); return }
                // Regression guard: BarWell inner box must size to its child and vertically center inside the 24px well
                for (const pair of [["bento", bentoMod], ["clock", clockMod], ["net", netMod], ["settings", cfgMod]]) {
                    const well = pair[1].children.find(c => c && c.contentH !== undefined)
                    if (!well) { root.fail(pair[0] + " missing BarWell"); return }
                    const inner = well.children.find(c => c && c.z === 1)   // the content box (children[0] is the full-size underlay slot)
                    if (!inner || inner.height <= 0 || inner.height >= 24) { root.fail(pair[0] + " inner height=" + (inner && inner.height)); return }
                    const mid = inner.y + inner.height / 2
                    if (Math.abs(mid - 12) > 1) { root.fail(pair[0] + " inner mid=" + mid + " y=" + inner.y + " h=" + inner.height); return }
                }
                console.log("CHECK_OK bar-modules-offscreen")
                Qt.quit()
            }
        }
    }
}
`)

    const dataDir = join(dir, "data")
    mkdirSync(join(dataDir, "applications"), { recursive: true })
    writeFileSync(join(dataDir, "applications/kitty.desktop"), "[Desktop Entry]\nType=Application\nName=kitty\nExec=true\n")
    const env = Object.assign({}, process.env, {
        QT_QPA_PLATFORM: "offscreen",
        XDG_RUNTIME_DIR: runtimeDir,
        XDG_STATE_HOME: stateDir,
        XDG_DATA_HOME: dataDir,     // one of the default pins is installed: a pin without its app has no button
        HOME: dir
    })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS

    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 15000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const hasOk = out.includes("CHECK_OK bar-modules-offscreen")
    const hasCheckFail = out.includes("CHECK_FAIL")
    const badWarn = out.split("\n").filter(l =>
        !isNoDesktopWarning(l) &&
        !/(Unable to find hyprland socket|quickshell\.service\.(pipewire|mpris|notifications)|setting window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|module failed|Required property)|WARN scene:/i.test(l)
    )
    ok(res.status === 0 && hasOk && !hasCheckFail && badWarn.length === 0, "offscreen bar modules smoke test", {
        status: res.status, hasOk, badWarn, tail: out.split("\n").slice(-20)
    })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(failed ? failed + " failing" : "all cases pass")
process.exit(failed ? 1 : 0)
