#!/usr/bin/env node
// sysinfo-check — services/sysinfo/SysInfoParse.js against a captured fastfetch sample (and the live one if present).
// Run: node tools/sysinfo-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const S = {}
vm.runInNewContext(readFileSync(root + "services/sysinfo/SysInfoParse.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(S, { parse, uptime, bytes, logo })", { S, JSON, Math, Number, String, Date, Array, isFinite, Infinity })

let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

const sample = JSON.stringify([
    { type: "OS", result: { prettyName: "CachyOS", name: "CachyOS Linux" } },
    { type: "Host", result: { name: "Modern 15 B7M" } },
    { type: "Kernel", result: { architecture: "x86_64", release: "7.3.6-3-cachyos" } },
    { type: "Uptime", result: { uptime: 125718040, bootTime: "2026-11-30T12:24:57.596+0100" } },
    { type: "Packages", result: { all: 1314, pacman: 1314, flatpak: 0 } },
    { type: "WM", result: { prettyName: "Hyprland", version: "0.57.2" } },
    { type: "Display", result: [{ output: { width: 1920, height: 1080, refreshRate: 60.001 } }] },
    { type: "CPU", result: { cpu: "AMD Ryzen 5 7430U", cores: { logical: 12 }, frequency: { max: 4390 } } },
    { type: "GPU", result: [{ vendor: "AMD", name: "Barcelo", type: "Integrated" }] },
    { type: "Memory", result: { total: 16101351424, used: 7148544000 } },
    { type: "Disk", result: [{ mountpoint: "/home", bytes: { total: 1, free: 1 } },
                             { mountpoint: "/", filesystem: "btrfs", bytes: { total: 507813089280, free: 451435925504 } }] }
])

check("parse-sample-rows-in-fastfetch-order", () => {
    const r = S.parse(sample, "/usr/bin/fish")
    assert.equal(r.ok, true)
    const m = Object.fromEntries(r.rows.map(x => [x.key, x.value]))
    assert.deepEqual(JSON.parse(JSON.stringify(r.rows.map(x => x.key))), ["OS", "HOST", "KERNEL", "UPTIME", "PACKAGES", "SHELL", "WM", "DISPLAY", "CPU", "GPU", "MEMORY", "DISK (/)"])
    assert.equal(m.OS, "CachyOS x86_64")
    assert.equal(m.UPTIME, "1d 10h 55m")
    assert.equal(m.PACKAGES, "1314 (pacman)")
    assert.equal(m.SHELL, "fish")
    assert.equal(m.DISPLAY, "1920x1080 @60Hz")
    assert.equal(m.CPU, "AMD Ryzen 5 7430U (12) @ 4.39 GHz")
    assert.equal(m.GPU, "AMD Barcelo [Integrated]")
    assert.equal(m.MEMORY, "6.7 GiB / 15.0 GiB (44%)")
    assert.equal(m["DISK (/)"], "52.5 GiB / 472.9 GiB (11%) - btrfs")
    assert.ok(r.bootMs > 0)
})

check("parse-garbage-is-not-ok", () => {
    assert.equal(S.parse("nope").ok, false)
    assert.equal(S.parse("{}").ok, false)
    assert.equal(S.parse("[]", "").ok, false)
})

check("uptime-format", () => {
    assert.equal(S.uptime(0), "0m")
    assert.equal(S.uptime(59 * 60000), "59m")
    assert.equal(S.uptime(61 * 60000), "1h 1m")
    assert.equal(S.uptime(1440 * 60000), "1d 0h 0m")
})

check("logo-trims-margin-and-ansi", () => {
    assert.equal(S.logo("\n   \x1b[31m/\\\x1b[0m  \n  /  \\\n\n"), " /\\\n/  \\")
})

const live = spawnSync(root + "tools/sysinfo.sh", ["json"], { encoding: "utf8", timeout: 15000 })
if (live.status === 0) check("parse-live-fastfetch", () => assert.equal(S.parse(live.stdout, "/bin/sh").ok, true))
else console.log("SKIP reading this machine with fastfetch: tools/sysinfo.sh exit " + live.status)

console.log(passed + " checks passed")
