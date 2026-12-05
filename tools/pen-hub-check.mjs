#!/usr/bin/env node
// pen-hub-check — the Control Hub (modules/hub, pen.dev sandbox control-hub.js). Static part: every modules/hub QML
// file stays under the 350-line ceiling, carries pragma ComponentBehavior: Bound where it has delegates, and has no
// hex colours or literal font sizes. Smoke part: mounts ControlHubContent offscreen in a FloatingWindow at 1600 px
// (3 columns), checks the reveal, the calendar (month step, a pinned day note shows its dot), the profile name write,
// a jump → closeRequested + launcher, the detail panels (Ui.controlHubView wifi / bt / audio / music / system: the right
// panel is in front with keyboard focus, Escape and the Back control return to the plain Hub, the system panel holds
// SystemStats only while it shows, the Wi-Fi tile chevron opens its panel), then the faultline skin, 900 px (2 columns) and 560 px (1 column); fails on any QML
// warning / TypeError / ReferenceError / "is not a type".
// PEN_HUB_SHOT=/path/hub.png saves hub.png, hub-faultline.png, hub-narrow.png and hub-panel-<view>.png. PEN_HUB_BANNER=/img overrides the banner.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, readdirSync, existsSync } from "node:fs"
import { spawnSync } from "node:child_process"
import vm from "node:vm"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }

// ---- static ----
const hubDir = join(root, "modules/hub")
for (const f of readdirSync(hubDir).filter(n => n.endsWith(".qml"))) {
    const src = readFileSync(join(hubDir, f), "utf8")
    ok(src.split("\n").length <= 351, f + " is over 350 lines")
    ok(!/#[0-9a-fA-F]{3,8}\b/.test(src.replace(/\/\/.*$/gm, "")), f + " has a hex colour")
    ok(!/pixelSize:\s*\d/.test(src), f + " has a literal font size")
    if (/Repeater|delegate:/.test(src)) ok(/pragma ComponentBehavior: Bound/.test(src), f + " has delegates but no ComponentBehavior: Bound")
    ok(!/"sh"|"bash"|-c"/.test(src), f + " shells out")
}
// HubRoute (shell.qml IPC connections / mixer / bento → Control Hub panel while a themed bar is up)
{
    const src = readFileSync(join(hubDir, "HubRoute.js"), "utf8").replace(".pragma library", "")
    const HR = {}
    vm.runInNewContext(src, HR)
    ok(HR.useHub({ barStyle: "classic" }, { activeBar: true }) === false, "HubRoute: classic + active bar keeps Bento")
    ok(HR.useHub({}, { activeBar: true }) === false, "HubRoute: no barStyle reads as classic")
    ok(HR.useHub({ barStyle: "faultline" }, { activeBar: true }) === true, "HubRoute: themed bar uses the Hub")
    ok(HR.useHub({ barStyle: "classic" }, { activeBar: false }) === true, "HubRoute: inactive top bar uses the Hub")
    ok(HR.useHub({ barStyle: "classic" }, null) === true, "HubRoute: no bar uses the Hub")
    ok(HR.hubView("wifi") === "wifi" && HR.hubView("bt") === "bt" && HR.hubView("audio") === "audio", "HubRoute: wifi/bt/audio map through")
    ok(HR.hubView("") === "" && HR.hubView("home") === "" && HR.hubView("agenda") === "" && HR.hubView("toString") === "", "HubRoute: other views open the plain Hub")
    const shellSrc = readFileSync(join(root, "shell.qml"), "utf8")
    for (const fn of ["connections", "mixer", "bento"])
        ok(new RegExp("function " + fn + "\\([^\\n]*HubRoute\\.useHub").test(shellSrc), "shell.qml " + fn + "() does not route through HubRoute")
}
console.log(failed ? "FAIL pen-hub static" : "PASS pen-hub static")

// ---- offscreen smoke ----
const shot = process.env.PEN_HUB_SHOT || ""
const shotFault = shot ? shot.replace(/\.png$/, "") + "-faultline.png" : ""
const shotNarrow = shot ? shot.replace(/\.png$/, "") + "-narrow.png" : ""
const sandboxBanner = "/home/bender/Documents/pen-shell-sandbox-recovered/assets/faultline-profile.jpg"
const sandboxWall = "/home/bender/Documents/pen-shell-sandbox-recovered/assets/walls/ridge.png"
const banner = process.env.PEN_HUB_BANNER || (existsSync(sandboxBanner) ? sandboxBanner : "")
const wall = existsSync(sandboxWall) ? "file://" + sandboxWall : ""
const dir = mkdtempSync(join(tmpdir(), "pen-hub-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const dd of [shellDir, runtimeDir, stateDir]) mkdirSync(dd, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.hub

ShellRoot {
    id: root
    settings.watchFiles: false        // other agents edit the symlinked tree: a live reload mid-run would void the checks
    property int closes: 0
    property int vi: 0
    readonly property string panelShot: "${shot ? shot.replace(/\.png$/, "") : ""}"
    readonly property var views: ["wifi", "bt", "audio", "music", "system"]
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function shoot(path, next) {
        if (!path) { next.start(); return }
        stage.grabToImage(r => { r.saveToFile(path); next.start() })
    }
    FloatingWindow {
        implicitWidth: 1600; implicitHeight: 1000; visible: true
        Item {
            id: stage
            width: 1600; height: 1000
            Rectangle { anchors.fill: parent; color: Theme.surface }
            Image { anchors.fill: parent; visible: hub.faultline; source: "${wall}"; fillMode: Image.PreserveAspectCrop }
            ControlHubContent { id: hub; anchors.fill: parent; open: true; onCloseRequested: root.closes++ }
        }
        Timer {
            interval: 900; running: true
            onTriggered: {
                if (hub.reveal < 0.99) { root.fail("hub did not reveal: " + hub.reveal); return }
                if (hub.mode !== 3) { root.fail("1600 px is not the 3-column grid: " + hub.mode); return }
                const cal = hub.calendarBlock
                const m0 = cal.viewMonth
                cal.stepMonth(1)
                if (cal.viewMonth === m0) { root.fail("month step did nothing"); return }
                cal.stepMonth(-1)
                const day = new Date(); day.setDate(day.getDate() === 1 ? 2 : 1)
                cal.choose(day)
                if (!TimeService.addNote(TimeService.dayKey(day), "Check the hub", "09:30")) { root.fail("addNote failed"); return }
                if (cal.noteDays[TimeService.dayKey(day)] !== true) { root.fail("note day not marked"); return }
                ShellState.set("layout", "profile.name", "Operator")
                if ("${banner}") ControlCenterService.setBannerPath("${banner}")
                if (((ShellState.layout.profile || {}).name) !== "Operator") { root.fail("profile name not written"); return }
                hub.forceActiveFocus()
                root.vi = 0
                viewOpen.start()
            }
        }
        // ── detail panels: open each view, check it is in front with focus, then Escape / Back return ──
        Timer {
            id: viewOpen; interval: 50
            onTriggered: { Ui.openHub(root.views[root.vi]); viewCheck.start() }
        }
        Timer {
            id: viewCheck; interval: 600
            onTriggered: {
                const v = root.views[root.vi], layer = hub.panelLayer, p = layer.panelItem
                if (Ui.controlHubView !== v) { root.fail("openHub did not set the view " + v); return }
                if (!layer.visible || layer.reveal < 0.99) { root.fail(v + ": panel layer not revealed " + layer.reveal); return }
                if (!p || p.panelKind !== v || !p.visible || p.height < 60) { root.fail(v + ": wrong / missing panel " + (p ? p.panelKind + " h" + p.height : "none")); return }
                if (!layer.activeFocus) { root.fail(v + ": panel layer has no keyboard focus (Escape would not reach it)"); return }
                if (v === "system" && (SystemStats.users < 1 || SystemStats.detailUsers < 1 || SysInfoService.users < 1)) { root.fail("system panel holds no SystemStats / SysInfo"); return }
                root.shoot(root.panelShot ? root.panelShot + "-panel-" + v + ".png" : "", viewEsc)
            }
        }
        Timer {
            id: viewEsc; interval: 50
            onTriggered: {
                if (root.vi % 2 === 0) hub.panelLayer.goBack(); else hub.panelLayer.backRequested()
                viewBack.start()
            }
        }
        Timer {
            id: viewBack; interval: 600
            onTriggered: {
                const v = root.views[root.vi], layer = hub.panelLayer
                if (Ui.controlHubView !== "") { root.fail(v + ": Escape / Back did not return to the plain Hub"); return }
                if (layer.visible || layer.panelItem) { root.fail(v + ": panel still shown after Escape"); return }
                if (!hub.activeFocus) { root.fail(v + ": focus did not return to the Hub"); return }
                if (v === "system" && (SystemStats.users !== 0 || SystemStats.detailUsers !== 0 || SysInfoService.users !== 0)) { root.fail("system panel leaked its holds"); return }
                root.vi++
                if (root.vi < root.views.length) { viewOpen.start(); return }
                hub.quickBlock.openPanel("wifi")      // the Wi-Fi tile chevron
                viewTile.start()
            }
        }
        Timer {
            id: viewTile; interval: 600
            onTriggered: {
                const p = hub.panelLayer.panelItem
                if (!p || p.panelKind !== "wifi") { root.fail("Wi-Fi tile chevron did not open the Wi-Fi panel"); return }
                hub.panelLayer.goBack()
                step2.start()
            }
        }
        Timer {
            id: step2; interval: 900
            onTriggered: root.shoot("${shot}", step3)
        }
        Timer {
            id: step3; interval: 100
            onTriggered: {
                if (hub.profileBlock.height < 200) { root.fail("profile block too short " + hub.profileBlock.height); return }
                ShellState.set("layout", "skin", "faultline")
                step4.start()
            }
        }
        Timer {
            id: step4; interval: 700
            onTriggered: {
                if (!hub.faultline) { root.fail("faultline skin not picked up"); return }
                root.shoot("${shotFault}", step5)
            }
        }
        Timer {
            id: step5; interval: 100
            onTriggered: { stage.width = 900; hub.anchors.fill = undefined; hub.width = 900; hub.height = 1000; step6.start() }
        }
        Timer {
            id: step6; interval: 500
            onTriggered: {
                if (hub.mode !== 2) { root.fail("900 px is not the 2-column grid: " + hub.mode); return }
                hub.width = 560
                step7.start()
            }
        }
        Timer {
            id: step7; interval: 500
            onTriggered: {
                if (hub.mode !== 1) { root.fail("560 px is not the 1-column grid: " + hub.mode); return }
                if (hub.contentH <= 1000) { root.fail("one column should scroll, contentH " + hub.contentH); return }
                stage.width = 560
                root.shoot("${shotNarrow}", step8)
            }
        }
        Timer {
            id: step8; interval: 100
            onTriggered: {
                hub.jump("apps")            // a jump asks to close first, then opens the launcher
                if (!Ui.launcherOpen || Ui.launcherMode !== "apps") { root.fail("Apps jump did not open the launcher"); return }
                Ui.launcherOpen = false
                hub.open = false
                step9.start()
            }
        }
        Timer {
            id: step9; interval: 700
            onTriggered: {
                if (root.closes < 1) { root.fail("jump did not ask to close"); return }
                if (hub.reveal > 0.01) { root.fail("hub did not fade out: " + hub.reveal); return }
                console.log("CHECK_OK pen-hub")
                Qt.quit()
            }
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
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /CHECK_FAIL|WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:|qml:.*Error/i.test(l))
    if (!out.includes("CHECK_OK pen-hub") || bad.length) { failed++; console.log("FAIL pen-hub smoke\n" + (bad.join("\n") || out.slice(-3000))) }
    else console.log("PASS pen-hub smoke")
    if (process.env.PEN_HUB_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK|qml/.test(l)).join("\n"))
} finally { rmSync(dir, { recursive: true, force: true }) }
process.exit(failed ? 1 : 0)
