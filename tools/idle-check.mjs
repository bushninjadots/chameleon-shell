#!/usr/bin/env node
// idle-check — tools/idle-settings.sh and idle-do.sh in throwaway homes, with stand-ins for hypridle, hyprctl, brightnessctl
// and the rest: a new computer gets a running hypridle with the times Settings shows, and a computer with an idle setup of its
// own (Bryce's settings backend, a hypridle.conf, swayidle) keeps exactly that one. Run: node tools/idle-check.mjs
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, unlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, skip } from "./check-env.mjs"

if (!hasProgram("jq") || !hasProgram("pgrep") || !hasProgram("setsid")) skip("jq, pgrep or setsid is missing")
const root = join(dirname(fileURLToPath(import.meta.url)), "..")
const box = mkdtempSync(join(tmpdir(), "chameleon-idle-"))
const homes = []
const put = (path, text, mode) => { mkdirSync(dirname(path), { recursive: true }); writeFileSync(path, text); if (mode) chmodSync(path, mode) }
const bin = join(box, "bin")
const stub = (name, body) => put(join(bin, name), "#!/bin/bash\n" + body + "\n", 0o755)
stub("hypridle", 'echo "hypridle $*" >> "$HOME/log"; while sleep 0.1; do [[ -d "$HOME" ]] || exit; done')
stub("swayidle", 'while sleep 0.1; do [[ -d "$HOME" ]] || exit; done')
// only this home's processes: the computer the check runs on may have a hypridle of its own
stub("pgrep", 'for p in $(PATH=/usr/bin:/bin pgrep "$@"); do tr "\\0" "\\n" < /proc/$p/environ 2>/dev/null | grep -qxF "HOME=$HOME" && echo $p; done; true')
for (const n of ["hyprctl", "systemctl", "qs"]) stub(n, `echo "${n} $*" >> "$HOME/log"`)
stub("brightnessctl", 'echo "brightnessctl $*" >> "$HOME/log"; [[ $1 != -m ]] || echo "screen,backlight,$(cat "$HOME/level"),50%,1000"')

const home = name => {
    const h = join(box, name), shell = join(h, ".config/quickshell/chameleon")
    for (const f of ["idle-settings.sh", "idle-do.sh"]) { mkdirSync(join(shell, "tools"), { recursive: true }); cpSync(join(root, "tools", f), join(shell, "tools", f)) }
    put(join(h, "log"), ""); homes.push(h)
    return h
}
const run = (h, script, args, path = bin + ":" + process.env.PATH) => {
    const r = spawnSync(join(h, ".config/quickshell/chameleon/tools", script), args, { encoding: "utf8", env: { HOME: h, PATH: path, LANG: "C.UTF-8", XDG_RUNTIME_DIR: h, WAYLAND_DISPLAY: "none", CHAMELEON_SYS_CLASS: join(h, "sys") } })
    return { code: r.status, out: r.stdout.trim(), err: r.stderr.trim() }
}
const idle = (h, ...args) => run(h, "idle-settings.sh", args)
const state = h => idle(h, "status").out
const log = h => readFileSync(join(h, "log"), "utf8")
const conf = ".local/state/chameleon/hypridle.conf", json = ".config/hypr/settings.json"
const timeouts = h => [...readFileSync(join(h, conf), "utf8").matchAll(/timeout = (\d+)\n\s*on-timeout = \S*\/(\S+(?: \S+)?)\n/g)].map(m => m[1] + " " + m[2])
const daemons = h => spawnSync(join(bin, "pgrep"), ["-x", "hypridle|swayidle"], { encoding: "utf8", env: { HOME: h, PATH: process.env.PATH } }).stdout.trim().split("\n").filter(Boolean)
process.on("exit", () => { for (const h of homes) for (const p of daemons(h)) try { process.kill(Number(p)) } catch {} ; rmSync(box, { recursive: true, force: true }) })

{   // a new computer
    const h = home("new home")          // a space, as in no sane home, must not break the commands
    put(join(h, ".config/hypr/hyprland.lua"), "-- hypridle would be nice\n")
    assert.equal(state(h), "stopped")
    assert.equal(idle(h, "start").code, 0); assert.equal(state(h), "running")
    assert.match(readFileSync(join(h, conf), "utf8"), /before_sleep_cmd = .*new\\ home.*\/tools\/lock\.sh\n/)
    const first = daemons(h)
    idle(h, "start"); assert.deepEqual(daemons(h), first, "a shell restart leaves a running one alone")
}
{
    const h = home("times")
    idle(h, "start")
    // what Settings shows before anything was chosen (services/IdleService.qml) is what runs
    const shown = k => Number(readFileSync(join(root, "services/IdleService.qml"), "utf8").match(new RegExp(`property int ${k}: (\\d+)`))[1])
    assert.deepEqual(timeouts(h), [`${shown("dim")} idle-do.sh dim`, `${shown("lock")} lock.sh`, `${shown("screenOff")} idle-do.sh screen-off`])
    assert.equal(shown("suspend"), 0)
    const first = daemons(h)
    assert.equal(idle(h, "set", "lock", "0").code, 0); assert.equal(idle(h, "set", "suspend", "900").code, 0)
    assert.deepEqual(timeouts(h), ["270 idle-do.sh dim", "600 idle-do.sh screen-off", "900 idle-do.sh suspend"], "never means never")
    assert.equal(daemons(h).length, 1); assert.notDeepEqual(daemons(h), first)
    assert.deepEqual(JSON.parse(readFileSync(join(h, json), "utf8")).idle, { dim: 270, lock: 0, screen_off: 600, suspend: 900, suspend_on_ac: false })
    for (const bad of [["lock", "-1"], ["lock", "1; x"], ["lock", "99999"], ["other", "5"], ["suspend_on_ac", "maybe"]]) assert.equal(idle(h, "set", ...bad).code, 2, bad.join(" "))
    // the user sets one up later: ours is not started beside it
    put(join(h, ".config/hypr/hypridle.conf"), "general {}\n")
    assert.equal(state(h), "own-stopped"); assert.equal(idle(h, "set", "lock", "60").code, 4)
    unlinkSync(join(h, ".config/hypr/hypridle.conf"))
    assert.equal(idle(h, "stop").code, 0); assert.equal(state(h), "stopped"); assert.ok(!existsSync(join(h, conf)))
}
{   // somebody's own setup, each kind: nothing is started and nothing written
    const kinds = {
        backend: h => put(join(h, ".config/hypr/backends/settings-backend.sh"), '#!/bin/bash\necho "backend $*" >> "$HOME/log"\n', 0o755),
        "own-stopped": h => put(join(h, ".config/hypr/hypridle.conf"), "general {}\n"),
        "own-stopped 2": h => put(join(h, ".config/hypr/parts/start.lua"), 'hl.exec_cmd("swayidle -w")\n'),
        own: h => spawnSync("setsid", ["-f", join(bin, "swayidle")], { env: { HOME: h, PATH: process.env.PATH }, stdio: "ignore" })
    }
    for (const kind in kinds) {
        const h = home("k-" + kind.replace(/ /g, "")); kinds[kind](h)
        assert.equal(state(h), kind.split(" ")[0]); assert.equal(idle(h, "start").code, 0)
        assert.ok(!existsSync(join(h, conf)) && !/hypridle/.test(log(h)), kind + " is left alone")
        assert.equal(idle(h, "set", "lock", "120").code, kind === "backend" ? 0 : 4)
        assert.equal(/backend apply idle/.test(log(h)), kind === "backend"); assert.equal(existsSync(join(h, json)), kind === "backend")
    }
}
{   // a test copy of the shell, and a computer without hypridle
    const h = home("copy"); mkdirSync(join(h, "qa")); cpSync(join(h, ".config/quickshell/chameleon"), join(h, "qa"), { recursive: true })
    const r = spawnSync(join(h, "qa/tools/idle-settings.sh"), ["start"], { env: { HOME: h, PATH: bin + ":" + process.env.PATH, XDG_RUNTIME_DIR: h, WAYLAND_DISPLAY: "none" } })
    assert.equal(r.status, 0); assert.equal(daemons(h).length, 0)
    if (!hasProgram("hypridle", ["--version"])) {
        const m = home("missing"), few = join(box, "few"); cpSync(bin, few, { recursive: true }); unlinkSync(join(few, "hypridle"))
        assert.equal(run(m, "idle-settings.sh", ["status"], few + ":" + process.env.PATH).out, "missing")
        const r2 = run(m, "idle-settings.sh", ["set", "lock", "60"], few + ":" + process.env.PATH)
        assert.equal(r2.code, 3); assert.match(r2.err, /not installed/)
    }
}
{   // what it does
    const h = home("acts"), act = a => { put(join(h, "log"), ""); assert.equal(run(h, "idle-do.sh", [a]).code, 0, a); return log(h) }
    assert.match(act("dim"), /^qs ipc .*call idle dim true$/m); assert.match(act("undim"), /call idle dim false/)
    mkdirSync(join(h, "sys/backlight/screen"), { recursive: true }); put(join(h, "level"), "700")
    assert.match(act("dim"), /-c backlight set 10%/); assert.match(act("undim"), /-c backlight set 700\n/)
    put(join(h, "level"), "60"); assert.doesNotMatch(act("dim"), /set/, "a screen darker than that is not made brighter")
    assert.match(act("screen-off"), /hyprctl dispatch dpms off/)
    put(join(h, ".config/hypr/hyprland.lua"), ""); assert.match(act("screen-on"), /hyprctl dispatch hl\.dsp\.dpms\(\{ action = "on" \}\)/)
    assert.match(act("wake"), /action = "on"/)
    put(join(h, "sys/power_supply/BAT0/type"), "Battery\n"); put(join(h, "sys/power_supply/BAT0/status"), "Charging\n")
    assert.equal(act("suspend"), "", "plugged in"); put(join(h, "sys/power_supply/BAT0/status"), "Discharging\n"); assert.match(act("suspend"), /systemctl suspend/)
    put(join(h, "sys/power_supply/BAT0/status"), "Full\n"); put(join(h, json), '{"idle":{"suspend_on_ac":true}}'); assert.match(act("suspend"), /systemctl suspend/)
}
{   // the shell's side: started with the shell, and every word the script can answer has its line in Settings
    const read = f => readFileSync(join(root, f), "utf8")
    assert.match(read("modules/EssentialsHost.qml"), /IdleService\.start\(\)[^]*IdleDim\.qml/)
    for (const word of ["own", "own-stopped", "missing", "stopped", "copy"]) assert.ok(read("modules/customizer/IdleLockCard.qml").includes(`case "${word}"`), word)
    for (const p of ["hypridle=hypridle", "fish=fish", "gallery-dl=gallery-dl"]) assert.ok(read("install.sh").includes(p), p + " is installed with the shell")
}
console.log("idle-check: ok")
