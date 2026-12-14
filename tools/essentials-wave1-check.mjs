#!/usr/bin/env node
// essentials-wave1-check — unit tests for InputParse.js, DriveParse.js + offscreen QML smoke for Wave 1 modules.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// ── 1. InputParse.js ────────────────────────────────────────────────────────────────────────────────
const IP = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/input/InputParse.js"), "utf8"))
    + "\n;Object.assign(IP, { shortLayout, parseMainKeyboard, parseLedLines })",
    { IP, JSON, String, Number, Array, Object, Boolean, RegExp, Math }
)

ok("shortLayout maps common keymaps",
    IP.shortLayout("English (UK)") === "UK"
    && IP.shortLayout("English (US)") === "US"
    && IP.shortLayout("Spanish") === "ES"
    && IP.shortLayout("German (no dead keys)") === "DE"
    && IP.shortLayout("Custom (PL)") === "PL"
    && IP.shortLayout("") === "US")

const kbParsed = IP.parseMainKeyboard(JSON.stringify({
    keyboards: [
        { name: "virtual", active_keymap: "English (US)", capsLock: false, numLock: false, main: false },
        { name: "main-kb", active_keymap: "Spanish", capsLock: true, numLock: true, main: true }
    ]
}))
ok("parseMainKeyboard picks main keyboard",
    kbParsed.name === "main-kb" && kbParsed.code === "ES" && kbParsed.capsLock === true && kbParsed.numLock === true, kbParsed)

const leds = IP.parseLedLines("kbd\t/sys/class/leds/asus::kbd_backlight\t2\t3\ncaps\t/sys/class/leds/input4::capslock\t1\t1\n")
ok("parseLedLines extracts kbd & caps LED paths",
    leds.kbdPath === "/sys/class/leds/asus::kbd_backlight" && leds.kbdVal === 2 && leds.kbdMax === 3
    && leds.capsPath === "/sys/class/leds/input4::capslock" && leds.capsVal === 1, leds)

// ── 2. DriveParse.js ────────────────────────────────────────────────────────────────────────────────
const DP = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/drives/DriveParse.js"), "utf8"))
    + "\n;Object.assign(DP, { formatBytes, parseDrives, diffArrivals })",
    { DP, JSON, String, Number, Array, Object, Boolean, RegExp, Math }
)

ok("formatBytes formats KB/MB/GB cleanly",
    DP.formatBytes(15000000000) === "15.0 GB" && DP.formatBytes(512000000) === "512 MB", DP.formatBytes(15000000000))

const drives = DP.parseDrives(JSON.stringify({
    blockdevices: [
        { name: "zram0", path: "/dev/zram0", fstype: "swap", size: 16000000000, mountpoint: "[SWAP]", rm: false, hotplug: false },
        { name: "nvme0n1", path: "/dev/nvme0n1", rm: false, hotplug: false, tran: "nvme", children: [
            { name: "nvme0n1p1", path: "/dev/nvme0n1p1", fstype: "vfat", size: 512000000, mountpoint: "/boot" },
            { name: "nvme0n1p2", path: "/dev/nvme0n1p2", fstype: "ext4", size: 500000000000, mountpoint: "/" }
        ]},
        { name: "sda", path: "/dev/sda", rm: true, hotplug: true, tran: "usb", model: "SanDisk Ultra", children: [
            { name: "sda1", path: "/dev/sda1", label: "PROJECTS", fstype: "exfat", size: 32000000000, mountpoint: "/run/media/bender/PROJECTS" },
            { name: "sda2", path: "/dev/sda2", label: "", fstype: "vfat", size: 4000000000, mountpoint: null }
        ]}
    ]
}))
ok("parseDrives keeps USB partitions and filters system mounts/swap", drives.length === 2, drives)
ok("parseDrives populates mounted/label/size/parentDev",
    drives[0].label === "PROJECTS" && drives[0].mounted === true && drives[0].parentDev === "/dev/sda"
    && drives[1].label === "SanDisk Ultra" && drives[1].mounted === false, drives)

const arrivals = DP.diffArrivals([drives[0]], drives)
ok("diffArrivals detects newly plugged partition", arrivals.length === 1 && arrivals[0].devPath === "/dev/sda2", arrivals)

// ── 3. Offscreen QML compile & instantiation smoke ──────────────────────────────────────────────────
const dir = mkdtempSync(join(tmpdir(), "essentials-w1-"))
try {
    const shellDir = join(dir, "shell")
    const rt = join(dir, "rt")
    const st = join(dir, "st")
    mkdirSync(shellDir, { recursive: true })
    mkdirSync(rt, { recursive: true })
    mkdirSync(st, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) {
        symlinkSync(join(root, sub), join(shellDir, sub))
    }
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules
import qs.modules.bar
import qs.modules.essentials

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    KbLayoutModule { id: kbMod }
    DrivesModule { id: drvMod }
    DriveToast { id: toast }
    PolkitOverlay { id: polkit }
    EssentialsHost { id: host }

    Timer {
        interval: 250; running: true
        onTriggered: {
            if (typeof polkit.registered !== "boolean") return root.fail("polkit registered missing")
            if (kbMod.Accessible.role !== Accessible.Button) return root.fail("kbMod accessible missing")
            if (drvMod.Accessible.role !== Accessible.Button) return root.fail("drvMod accessible missing")
            if (!InputWatchService.layoutCode) return root.fail("InputWatchService layoutCode missing")
            if (typeof DriveService.count !== "number") return root.fail("DriveService count missing")
            console.log("CHECK_OK")
            Qt.quit()
        }
    }
}
`)
    const env = Object.assign({}, process.env, {
        QT_QPA_PLATFORM: "offscreen",
        XDG_RUNTIME_DIR: rt,
        XDG_STATE_HOME: st,
        HOME: dir,
        QML_DISABLE_DISK_CACHE: "1"
    })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE

    const res = spawnSync("quickshell", ["-p", shellDir], {
        env, encoding: "utf8", timeout: 15000
    })
    ok("offscreen QML smoke loads Polkit, Osd, Drives & KbLayout cleanly",
        res.status === 0 && (res.stdout || "").includes("CHECK_OK"),
        { status: res.status, stdout: res.stdout, stderr: res.stderr })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log("essentials-wave1-check: " + pass + "/" + pass + " checks passed")
