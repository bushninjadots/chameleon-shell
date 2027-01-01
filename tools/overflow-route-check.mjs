#!/usr/bin/env node
// overflow-route-check — verifies chameleon-g6x (+N interactive overflow route to scrollable view + focus return)
// for both fitted notch bays (DynamicBar) and expander pockets (ExpanderStrip).
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawn, spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const qsBin = ["quickshell", "qs"].find(c => spawnSync(c, ["--version"], { stdio: "ignore" }).status === 0)
assert.ok(qsBin, "quickshell/qs binary required")

// 1. Static wiring checks
const ovSrc = readFileSync(join(root, "modules/bar/OverflowBadge.qml"), "utf8")
const dySrc = readFileSync(join(root, "modules/DynamicBar.qml"), "utf8")
const exStripSrc = readFileSync(join(root, "modules/bar/ExpanderStrip.qml"), "utf8")
const exModSrc = readFileSync(join(root, "modules/bar/ExpanderModule.qml"), "utf8")

assert.ok(/OverflowBadge\s*\{/.test(dySrc) && /hiddenKeys:\s*tabWrap\.hiddenKeys/.test(dySrc), "DynamicBar wires OverflowBadge with hiddenKeys")
// a row that takes modules out of its model to fit rebuilds them, reads their loading widths and never settles
assert.ok(!/model:\s*(tabWrap|cs)\.shownKeys/.test(dySrc + exStripSrc) && /overflowHidden:\s*index >= tabWrap\.shownKeys\.length/.test(dySrc), "fitted rows hide modules past the room, never rebuild them")
assert.ok(/OverflowBadge\s*\{/.test(exStripSrc) && /hiddenKeys:\s*cs\.hiddenKeys/.test(exStripSrc), "ExpanderStrip wires OverflowBadge with hiddenKeys")
assert.ok(/leftStrip\.overflowOpen \|\| rightStrip\.overflowOpen/.test(exModSrc), "ExpanderModule holds open while OverflowBadge popup is open")
assert.ok(/Flickable\s*\{/.test(ovSrc) && /Controls\.ScrollIndicator\.vertical/.test(ovSrc) && /badge\.forceActiveFocus/.test(ovSrc), "OverflowBadge provides scrollable view and focus return")
console.log("PASS static wiring checks")

// 2. Offscreen Quickshell interactive route & focus-return test
const dir = mkdtempSync(join(tmpdir(), "cham-overflow-"))
const homeDir = join(dir, "home"), runDir = join(dir, "run"), binDir = join(dir, "bin"), shellDir = join(dir, "shell")
mkdirSync(join(homeDir, ".config"), { recursive: true })
mkdirSync(join(homeDir, ".cache"), { recursive: true })
mkdirSync(runDir, { recursive: true })
mkdirSync(binDir, { recursive: true })
mkdirSync(shellDir, { recursive: true })
for (const sub of ["services", "components", "modules", "tools", "presets"]) {
    symlinkSync(join(root, sub), join(shellDir, sub))
}
const cavaMock = join(binDir, "cava")
writeFileSync(cavaMock, "#!/usr/bin/env bash\nsleep 10 & wait\n")
chmodSync(cavaMock, 0o755)

writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import "services"
import "modules/bar"
import "modules/bar/ModuleCatalog.js" as Catalog

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    FloatingWindow {
        id: win
        visible: true
        width: 480
        height: 360

        QtObject {
            id: stubBar
            property string barId: "top"
            property bool isBottom: false
            property string notifyLog: ""
            property int notifyCount: 0
            function resolveModuleSource(k) { return Catalog.resolveModuleSource(k) }
            function notifyExpander(k, on) {
                notifyLog = k + ":" + (on ? "1" : "0")
                if (on) notifyCount++
            }
        }

        OverflowBadge {
            id: badge
            x: 20; y: 20
            barWin: stubBar
            inlinePreview: true
            sectionPrefix: "notch0"
            hiddenKeys: ["net", "volume", "clock", "settings", "herdr", "layout", "updates", "shot"]
        }
    }

    Timer {
        interval: 250; running: true
        onTriggered: {
            if (!badge.visible || !badge.activeFocusOnTab || badge.count !== 8) {
                root.fail("badge initial state wrong vis=" + badge.visible + " cnt=" + badge.count); return
            }
            if (!badge.Accessible || badge.Accessible.name.indexOf("8 hidden") < 0) {
                root.fail("badge accessible name missing: " + (badge.Accessible ? badge.Accessible.name : "none")); return
            }
            badge.forceActiveFocus()
            badge.toggle()
            waitOpen.start()
        }
    }

    Timer {
        id: waitOpen; interval: 220
        onTriggered: {
            if (!badge.overflowOpen || !badge.sheetItem) {
                root.fail("overflow sheet did not open"); return
            }
            if (stubBar.notifyLog !== "overflow:notch0:1" || stubBar.notifyCount < 1) {
                root.fail("bar notifyExpander did not trigger: " + stubBar.notifyLog); return
            }
            const sheet = badge.sheetItem
            if (!sheet.closeButton.activeFocus) {
                root.fail("focus did not enter scrollable overflow view closeButton"); return
            }
            const flick = sheet.listView
            if (!flick.interactive || flick.contentHeight <= flick.height) {
                root.fail("overflow Flickable not scrollable ch=" + flick.contentHeight + " h=" + flick.height); return
            }
            // Close via sheet button/escape and verify focus returns to +N badge
            badge.close()
            waitClose.start()
        }
    }

    Timer {
        id: waitClose; interval: 180
        onTriggered: {
            if (badge.overflowOpen || stubBar.notifyLog !== "overflow:notch0:0") {
                root.fail("overflow sheet did not close cleanly log=" + stubBar.notifyLog); return
            }
            if (!badge.activeFocus) {
                root.fail("focus did not return to +N badge on close"); return
            }
            // Auto-close when overflow shrinks to 0
            badge.toggle()
            waitReopen.start()
        }
    }

    Timer {
        id: waitReopen; interval: 140
        onTriggered: {
            if (!badge.overflowOpen) { root.fail("reopen failed"); return }
            badge.hiddenKeys = []
            if (badge.open || badge.overflowOpen || badge.visible) {
                root.fail("badge did not auto-close when hiddenKeys cleared"); return
            }
            console.log("CHECK_OVERFLOW_OK")
            Qt.quit()
        }
    }
}
`)

const env = {
    ...process.env,
    HOME: homeDir,
    XDG_CONFIG_HOME: join(homeDir, ".config"),
    XDG_CACHE_HOME: join(homeDir, ".cache"),
    XDG_RUNTIME_DIR: runDir,
    QT_QPA_PLATFORM: "offscreen",
    PATH: `${binDir}:${process.env.PATH || ""}`
}
delete env.WAYLAND_DISPLAY
delete env.DBUS_SESSION_BUS_ADDRESS

const res = await new Promise((resolve, reject) => {
    const proc = spawn(qsBin, ["--no-color", "-p", shellDir], { env })
    let out = ""
    proc.stdout.on("data", d => { out += d.toString() })
    proc.stderr.on("data", d => { out += d.toString() })
    const t = setTimeout(() => proc.kill("SIGKILL"), 10000)
    proc.on("close", code => { clearTimeout(t); resolve({ code, out }) })
    proc.on("error", err => { clearTimeout(t); reject(err) })
})
rmSync(dir, { recursive: true, force: true })

const bad = res.out.split(/\r?\n/).filter(l => (/\b(ERROR|FATAL)\b|CHECK_FAIL/.test(l)) && !l.includes("quickshell.service."))
assert.ok(res.code === 0 && res.out.includes("CHECK_OVERFLOW_OK") && bad.length === 0, "overflow route check failed:\n" + res.out)
console.log("PASS offscreen OverflowBadge open -> scrollable Flickable -> close focus return -> auto-close")
console.log("ALL 2 OVERFLOW ROUTE CHECKS PASSED")
