import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("../", import.meta.url))
const shell = readFileSync(join(root, "shell.qml"), "utf8")
assert.ok(shell.trimEnd().split("\n").length <= 200, "shell.qml exceeds 200 lines")
assert.match(shell, /active: Ui\.windowSwitcherOpen; WindowSwitcher \{\}/)
assert.match(shell, /active: Ui\.updatesPanelOpen; UpdatesPanel \{\}/)
assert.match(shell, /function switcher\(\): void \{ Ui\.windowSwitcherOpen = !Ui\.windowSwitcherOpen/)
assert.match(shell, /function updates\(\): \w+ \{ return "repo="/)
assert.match(shell, /function updatesPanel\(\): void \{ Ui\.updatesPanelOpen = !Ui\.updatesPanelOpen/)
console.log("PASS overlay mounts, IPC wiring and shell line ceiling")

const fixture = mkdtempSync(join(tmpdir(), "chameleon-overlay-"))
try {
    for (const dir of ["services", "components", "presets"]) {
        symlinkSync(join(root, dir), join(fixture, dir))
    }
    const runtime = join(fixture, "runtime")
    const bin = join(fixture, "bin")
    for (const dir of [runtime, bin, join(fixture, "tools")]) mkdirSync(dir, { mode: 0o700 })
    const stub = (path, body) => writeFileSync(join(fixture, path), "#!/bin/sh\n" + body + "\n", { mode: 0o700 })
    stub("bin/hyprctl", "exit 0")
    stub("tools/hypr-query.sh", `[ "$1" = windows ] || exit 0
cat <<'JSON'
{"id":2}
---
{"address":"0xb"}
---
[{"address":"0xa","class":"example","title":"Zulu","workspace":{"id":2}},{"address":"0xb","class":"example","title":"Alpha","workspace":{"id":2}},{"address":"0xc","class":"example","title":"Other","workspace":{"id":1}}]
JSON`)
    stub("tools/check-updates.sh", `COUNT=0
    [ ! -f "$UPDATES_COUNT_FILE" ] || COUNT=$(cat "$UPDATES_COUNT_FILE")
    COUNT=$((COUNT + 1))
    printf '%s' "$COUNT" > "$UPDATES_COUNT_FILE"
    if [ "$COUNT" -ge 3 ]; then
        printf '%s\\n' '{"ok":true,"repo":0,"aur":0,"list":[]}'
    else
        printf '%s\\n' '{"ok":true,"repo":1,"aur":1,"list":["repo-pkg 1 -> 2","aur-pkg 3 -> 4"]}'
    fi`)

    // Qt's offscreen backend cannot construct layer-shell windows. Keep the
    // real panel bodies and use FloatingWindow for the screen-level wrapper.
    for (const name of ["WindowSwitcher", "UpdatesPanel"]) {
        const source = readFileSync(join(root, "modules", name + ".qml"), "utf8")
        const offscreen = source.replace(/^PanelWindow \{/m, "FloatingWindow {")
            .replace(/^    anchors \{ top: true; bottom: true; left: true; right: true \}$/m,
                "    implicitWidth: 800\n    implicitHeight: 600")
            .replace(/^    (exclusionMode|WlrLayershell\.\w+): .*\n/gm, "")
        writeFileSync(join(fixture, name + ".qml"), offscreen)
    }
    symlinkSync(join(root, "modules"), join(fixture, "modules"))

    writeFileSync(join(fixture, "shell.qml"), `import QtQuick
import Quickshell
import qs.services

ShellRoot {
    id: root
    settings.watchFiles: false
    property int phase: 0
    property int ticks: 0
    function check(ok, message) {
        if (!ok) {
            console.error("OVERLAY_FAIL " + message)
            Qt.quit()
        }
        return ok
    }
    WindowSwitcher { id: switcher }
    UpdatesPanel { id: updates }

    Timer {
        repeat: true
        running: true
        interval: 50
        onTriggered: {
            if (!root.check(++root.ticks < 100, "timed out in phase " + root.phase)) return
            switch (root.phase) {
            case 0:
                if (!root.check(!switcher.visible && !updates.visible && !Hypr.windowUsers && !UpdatesService.users, "hidden demand")) return
                Ui.windowSwitcherOpen = true
                root.phase++
                break
            case 1:
                if (!switcher.windows.length) return
                if (!root.check(switcher.visible && Hypr.windowUsers === 1, "window demand")
                    || !root.check(switcher.windows.map(client => client.address).join(",") === "0xc,0xb,0xa", "window sort")
                    || !root.check(switcher.selectedIndex === 1, "initial active selection")) return
                switcher.move(1)
                switcher.move(1)
                if (!root.check(switcher.selectedIndex === 0, "forward wrap")) return
                switcher.move(-1)
                if (!root.check(switcher.selectedIndex === 2, "reverse wrap")) return
                Ui.windowSwitcherOpen = false
                Ui.updatesPanelOpen = true
                root.phase++
                break
            case 2:
                if (!UpdatesService.checked || UpdatesService.checking) return
                if (!root.check(!switcher.visible && Hypr.windowUsers === 0, "window demand released")
                    || !root.check(updates.visible && UpdatesService.users === 1, "updates demand")
                    || !root.check(UpdatesService.ok && UpdatesService.total === 2
                        && UpdatesService.list[1] === "aur-pkg 3 -> 4", "updates payload")) return
                UpdatesService.refresh()
                if (!root.check(UpdatesService.checking, "refresh starts another check")) return
                UpdatesService.refresh()
                if (!root.check(UpdatesService.refreshPending, "refresh during an active check is queued")) return
                root.phase++
                break
            case 3:
                if (UpdatesService.checking) return
                Ui.updatesPanelOpen = false
                if (!root.check(!updates.visible && UpdatesService.users === 0, "updates demand released")) return
                if (!root.check(!UpdatesService.refreshPending, "queued refresh was drained")) return
                UpdatesService.upgradeFinished()
                if (!root.check(UpdatesService.checking, "upgrade completion starts a refresh without visible users")) return
                root.phase++
                break
            case 4:
                if (UpdatesService.checking) return
                if (!root.check(UpdatesService.ok && UpdatesService.total === 0 && UpdatesService.list.length === 0,
                    "post-upgrade count replaces the stale package list")) return
                console.log("OVERLAY_PASS")
                Qt.quit()
                break
            }
        }
    }
}
`)
    const env = {
        ...process.env,
        HOME: fixture,
        PATH: bin + ":" + process.env.PATH,
        QT_QPA_PLATFORM: "offscreen",
        XDG_CONFIG_HOME: join(fixture, "config"),
        XDG_CACHE_HOME: join(fixture, "cache"),
        XDG_RUNTIME_DIR: runtime,
        XDG_STATE_HOME: join(fixture, "xdg-state"),
        UPDATES_COUNT_FILE: join(fixture, "updates-count")
    }
    for (const key of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[key]

    const result = spawnSync("qs", ["--no-color", "-p", fixture], { env, encoding: "utf8", timeout: 10000 })
    const log = (result.stdout || "") + (result.stderr || "")
    assert.equal(result.status, 0, result.error ? String(result.error) + "\n" + log : log)
    assert.match(log, /OVERLAY_PASS/)
    assert.doesNotMatch(log, /OVERLAY_FAIL|TypeError|ReferenceError|Binding loop|is not a type|Cannot assign|Unable to assign/)
    console.log("PASS offscreen overlay mounts, window ordering and selection, updates refresh and demand cleanup")
} finally {
    rmSync(fixture, { recursive: true, force: true })
}
