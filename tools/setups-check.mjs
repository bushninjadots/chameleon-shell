#!/usr/bin/env node
import { mkdtempSync, symlinkSync, writeFileSync, rmSync, mkdirSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { spawnSync } from "node:child_process"
import assert from "node:assert/strict"

const root = fileURLToPath(new URL("..", import.meta.url))
const dir = mkdtempSync(join(tmpdir(), "setups-check-"))
try {
    for (const name of ["components", "services", "modules", "tools", "presets"])
        symlinkSync(join(root, name), join(dir, name))
    mkdirSync(join(dir, "state"))
    const items = process.env.SETUPS_DATA ? JSON.parse(process.env.SETUPS_DATA) :
        ["Code", "Gaming", "Study", "Chill"].map(id => ({ id: id.toLowerCase(), name: id, desc: "Workspace " + id, modes: [] }))
    writeFileSync(join(dir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules
ShellRoot {
    ${process.env.SETUPS_WAYLAND === "1" ? "PanelWindow" : "FloatingWindow"} {
        visible: true
        implicitWidth: sheet.implicitWidth
        implicitHeight: sheet.implicitHeight
        SetupsSheet {
            id: sheet
            anchors.fill: parent
            setups: ${JSON.stringify(items)}
            status: "No setups"
            property string action: ""
            onChoose: mode => action = mode
            onLaunch: i => action = "launch" + i
        }
        Timer {
            running: true
            interval: 450
            onTriggered: {
                sheet.reset()
                sheet.step(1)
                sheet.accept()
                if (sheet.action !== "launch1") throw Error("setup navigation")
                sheet.switchPage(true)
                sheet.accept()
                if (sheet.action !== "gaming" || sheet.entries.length !== 8) throw Error("gaming shortcut")
                sheet.step(1)
                sheet.accept()
                if (sheet.action !== "focus") throw Error("study profile")
                sheet.switchPage(false)
                sheet.accept()
                if (sheet.action !== "launch2") throw Error("paired setup")
                sheet.reset()
                sheet.switchPage(true)
                sheet.step(-1)
                sheet.accept()
                if (sheet.action !== "presentation") throw Error("profile wrap")
                sheet.point(1)
                if (Quickshell.env("SETUPS_APPS")) sheet.switchPage(false)
                capture.start()
            }
        }
        Timer {
            id: capture
            interval: 220
            onTriggered: {
                sheet.grabToImage(result => {
                    if (Quickshell.env("SETUPS_SHOT")) result.saveToFile(Quickshell.env("SETUPS_SHOT"))
                    sheet.setups = []
                    sheet.reset()
                    sheet.switchPage(true)
                    sheet.step(-1)
                    sheet.accept()
                    if (sheet.action !== "presentation") throw Error("empty setups")
                    console.log("SETUPS_OK")
                    Qt.quit()
                })
            }
        }
    }
}`)
    const env = { ...process.env, HOME: dir, XDG_RUNTIME_DIR: dir, XDG_STATE_HOME: dir, QT_QPA_PLATFORM: "offscreen" }
    for (const key of ["WAYLAND_DISPLAY", "DBUS_SESSION_BUS_ADDRESS", "HYPRLAND_INSTANCE_SIGNATURE"]) delete env[key]
    if (process.env.SETUPS_WAYLAND === "1") {
        env.QT_QPA_PLATFORM = "wayland"
        env.WAYLAND_DISPLAY = join(process.env.XDG_RUNTIME_DIR, process.env.WAYLAND_DISPLAY)
    }
    const run = spawnSync("qs", ["-p", dir], { env, encoding: "utf8", timeout: 8000 })
    const log = run.stdout + run.stderr
    assert.ok(run.status === 0 && log.includes("SETUPS_OK") && !/TypeError|ReferenceError|Binding loop|WARN.*@|ERROR:/.test(log), log)
    console.log("Setups navigation and render passed")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
