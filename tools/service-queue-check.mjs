#!/usr/bin/env node
// service-queue-check — work that must not get lost while a command is still running: ejecting a stick with several
// mounted partitions, undoing a display change that is still being applied, and deleting clipboard entries quickly.
// Also: a power mode picked by hand stays, although the context sets one by itself.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, skip } from "./check-env.mjs"

if (!hasProgram("qs")) skip("needs Quickshell (qs)")
const root = fileURLToPath(new URL("..", import.meta.url))
const dir = mkdtempSync(join(tmpdir(), "service-queue-"))
const log = join(dir, "log")
const stub = (path, body) => { writeFileSync(path, "#!/bin/sh\n" + body + "\n"); chmodSync(path, 0o755) }
try {
    for (const name of ["components", "services", "modules", "presets"]) symlinkSync(join(root, name), join(dir, name))
    for (const name of ["state", "tools", "bin", "home", "run"]) mkdirSync(join(dir, name), { mode: 0o700 })
    for (const name of readdirSync(join(root, "tools"))) symlinkSync(join(root, "tools", name), join(dir, "tools", name))
    const replace = (name, body) => { rmSync(join(dir, "tools", name)); stub(join(dir, "tools", name), body) }
    replace("display-ctl.sh", `[ "$1" = list ] && { echo '[]'; exit; }\nshift; sleep 0.3; echo "display $*" >>${log}`)
    replace("clip-action.sh", `sleep 0.2; echo "clip $2" >>${log}`)
    replace("drives-query.sh", `echo '{"blockdevices":[]}'`)
    replace("drives-watch.sh", "sleep 20")
    stub(join(dir, "bin/udisksctl"), `sleep 0.1; echo "disk $1 $3" >>${log}`)
    writeFileSync(join(dir, "mode"), "performance")
    stub(join(dir, "bin/powerprofilesctl"), `if [ "$1" = set ]; then echo "power $2" >>${log}; printf %s "$2" >${dir}/mode; exit; fi
for m in performance balanced power-saver; do [ "$(cat ${dir}/mode)" = $m ] && echo "* $m:" || echo "  $m:"; done`)
    writeFileSync(join(dir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.launcher
ShellRoot {
    QtObject { id: fake; property string toolDir: Quickshell.shellDir + "/tools"; property var fileQuery: null; property var transQuery: null }
    LauncherSources { id: src; launcher: fake }
    Timer {
        interval: 700; running: true
        onTriggered: {
            const part = (d, m, p) => ({ devPath: d, mounted: m, mountPoint: m ? "/run/media/x" : "", parentDev: p })
            DriveService.drives = [part("/dev/sdb1", true, "/dev/sdb"), part("/dev/sdb2", true, "/dev/sdb"), part("/dev/sdc1", true, "/dev/sdc")]
            DriveService.eject("/dev/sdb1", "/dev/sdb")
            for (const t of ["a", "b", "c"]) src.deleteRaw(t)
            DisplayService._applySpecs(["new"], false)
            DisplayService._backupSpecs = ["old"]
            DisplayService.revertActive = true
            DisplayService.revertNow()          // while "new" is still being applied
        }
    }
    Timer { interval: 300; running: true; onTriggered: { ContextProfile.current; ShellState.set("layout", "contextAutoPower", true) } }
    Timer { interval: 1500; running: true; onTriggered: BentoPowerService.select("power-saver") }
    Timer { interval: 2600; running: true; onTriggered: Qt.quit() }
}
`)
    const run = spawnSync("qs", ["-p", dir], { encoding: "utf8", timeout: 30000, env: { ...process.env, QT_QPA_PLATFORM: "offscreen",
        HOME: join(dir, "home"), XDG_RUNTIME_DIR: join(dir, "run"), PATH: join(dir, "bin") + ":" + process.env.PATH } })
    const lines = existsSync(log) ? readFileSync(log, "utf8").trim().split("\n") : []
    const of = kind => lines.filter(l => l.startsWith(kind + " ")).map(l => l.slice(kind.length + 1))
    const tail = (run.stdout + run.stderr).slice(-1500)
    assert.deepEqual(of("disk"), ["unmount /dev/sdb1", "unmount /dev/sdb2", "power-off /dev/sdb"], tail)
    assert.deepEqual(of("clip"), ["a", "b", "c"], tail)
    assert.deepEqual(of("display"), ["new", "old"], tail)
    assert.deepEqual(of("power"), ["balanced", "power-saver"], tail)
    console.log("PASS nothing is lost while a command is still running")
} finally { rmSync(dir, { recursive: true, force: true }) }
