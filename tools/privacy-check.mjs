#!/usr/bin/env node
// privacy-check — tools/privacy.py, privacy-watch.py, setups.py and sound.sh in throwaway homes, with stand-ins for PipeWire's
// programs: who counts as using the mic, camera or screen, panic and back, settings that keep the rest of the file, and a
// computer with helpers of its own keeps them. Run: node tools/privacy-check.mjs
import assert from "node:assert/strict"
import { spawn, spawnSync } from "node:child_process"
import { cpSync, existsSync, lstatSync, mkdirSync, mkdtempSync, openSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, skip } from "./check-env.mjs"

for (const p of ["jq", "python3", "setpriv", "stdbuf"]) if (!hasProgram(p)) skip(p + " is missing")
const root = join(dirname(fileURLToPath(import.meta.url)), "..")
const box = mkdtempSync(join(tmpdir(), "chameleon-privacy-"))
process.on("exit", () => rmSync(box, { recursive: true, force: true }))
const put = (path, text, mode = 0o644) => { mkdirSync(dirname(path), { recursive: true }); writeFileSync(path, text, { mode }) }
const bin = join(box, "bin"), stub = (name, body) => put(join(bin, name), "#!/bin/bash\n" + body + "\n", 0o755)
stub("pw-dump", 'cat "$HOME/dump.json"')
stub("pw-link", 'echo first; while [[ -d "$HOME" ]]; do [[ ! -e "$HOME/event" ]] || { rm "$HOME/event"; echo changed; }; sleep 0.05; done')
stub("wpctl", `echo "wpctl $*" >> "$HOME/log"
n=$2; [[ $n == @* ]] && n=1
case $1 in get-volume) [[ -e $HOME/mic$n ]] || exit 1; echo "Volume: 0.50$(cat "$HOME/mic$n")" ;;
  set-mute) [[ -e $HOME/mic$n ]] || exit 1; v=$3; [[ $v == toggle ]] && { [[ -s $HOME/mic$n ]] && v=0 || v=1; }; if [[ $v == 1 ]]; then echo -n " [MUTED]"; fi > "$HOME/mic$n" ;; esac`)
for (const n of ["wl-copy", "cliphist", "pw-play", "qs"]) stub(n, `echo "${n} $*" >> "$HOME/log"`)
const home = name => {
    const h = join(box, name); mkdirSync(join(h, "shell/tools"), { recursive: true }); mkdirSync(join(h, "dev"))
    for (const f of ["privacy.py", "privacy-watch.py", "setups.py", "sound.sh"]) cpSync(join(root, "tools", f), join(h, "shell/tools", f))
    put(join(h, "shell/tools/lock.sh"), '#!/bin/bash\necho "lock" >> "$HOME/log"\n', 0o755); put(join(h, "log"), "")
    put(join(h, "dump.json"), JSON.stringify(dump()))
    return h
}
const envOf = h => ({ HOME: h, PATH: bin + ":" + process.env.PATH, XDG_RUNTIME_DIR: h, LANG: "C.UTF-8", CHAMELEON_DEV: join(h, "dev") })
const run = (h, script, ...args) => { const r = spawnSync(join(h, "shell/tools", script), args, { encoding: "utf8", env: envOf(h) }); return { code: r.status, out: r.stdout.trim(), err: r.stderr.trim() } }
const state = h => JSON.parse(run(h, "privacy.py", "state").out)
const log = h => readFileSync(join(h, "log"), "utf8")
const until = async (what, test) => { for (let i = 0; i < 160; i++) { if (test()) return; await new Promise(r => setTimeout(r, 50)) } assert.fail("timed out: " + what) }
const settings = ".config/hypr/settings.json"

const node = (id, cls, name, more = {}) => ({ id, type: "PipeWire:Interface:Node", info: { props: { "media.class": cls, "node.name": name, ...more } } })
const link = (id, a, b) => ({ id, type: "PipeWire:Interface:Link", info: { "output-node-id": a, "input-node-id": b } })
function dump(...links) {
    return [node(1, "Audio/Source", "desk"), node(2, "Audio/Source", "headset"), node(3, "Audio/Sink", "speakers"),
        node(4, "Video/Source", "v4l2_input.cam"), node(5, "Video/Source", "xdg-desktop-portal-hyprland"),
        { id: 9, type: "PipeWire:Interface:Client", info: { props: { "application.name": "Call  App" } } },
        node(20, "Stream/Input/Audio", "x", { "client.id": 9 }), node(21, "Stream/Input/Audio", "cava"), node(22, "Stream/Input/Video", "studio", { "application.name": "Studio" }),
        ...links.map(([a, b], i) => link(100 + i, a, b))]
}

{   // the watcher
    const h = home("watch"), out = join(h, "hypr-privacy.json"), read = () => { try { return JSON.parse(readFileSync(out, "utf8")) } catch { return {} } }
    const p = spawn("python3", ["-I", join(h, "shell/tools/privacy-watch.py")], { env: envOf(h) }); let said = ""; p.stdout.on("data", d => said += d)
    await until("first reading", () => read().mic)
    assert.deepEqual([read().mic, read().cam, read().screen], [[], [], []])
    const now = async (what, links, want) => { put(join(h, "dump.json"), JSON.stringify(dump(...links))); put(join(h, "event"), ""); await until(what, () => JSON.stringify([read().mic, read().cam, read().screen]) === JSON.stringify(want)) }
    await now("a call", [[1, 20], [4, 22]], [["Call App"], ["Studio"], []]); assert.ok(read().since.mic > 0)
    await now("music bars listen to the speakers", [[3, 21]], [[], [], []]); assert.deepEqual(read().since, {})
    await now("a shared screen", [[5, 22]], [[], [], ["Studio"]])
    const lines = () => said.trim().split("\n").length
    await until("a line for each change", () => lines() >= 4)      // the file is written first, its line follows
    assert.equal(lines(), 4, "one line for each change")
    put(join(h, "dev/video0"), "")
    const cam = spawn("sleep", ["60"], { stdio: [openSync(join(h, "dev/video0")), "ignore", "ignore"] })
    await until("a camera opened without PipeWire", () => (read().cam || []).includes("sleep")); cam.kill()
    const second = spawn("python3", ["-I", join(h, "shell/tools/privacy-watch.py")], { env: envOf(h) })
    p.kill(); await new Promise(r => p.on("exit", r))
    await until("the second takes over", () => (read().screen || []).length === 1)
    second.kill(); await new Promise(r => second.on("exit", r)); assert.ok(!existsSync(out), "nothing stale stays")
    put(join(h, ".config/hypr/scripts/privacy-watch.py"), "")
    assert.equal(run(h, "privacy-watch.py").code, 0); assert.ok(!existsSync(out), "their own watcher is left to it")
}
{   // the panel's switches
    const h = home("panel"); put(join(h, "mic1"), ""); put(join(h, "mic2"), " [MUTED]")
    let s = state(h); assert.deepEqual([s.builtin, s.mic_muted, s.panic, s.share_mode, s.clear_on_lock, s.lock_sound], [true, false, null, true, false, true])
    run(h, "privacy.py", "mic"); assert.equal(state(h).mic_muted, true); run(h, "privacy.py", "mic")
    assert.equal(run(h, "privacy.py", "panic", "go").code, 0); await until("lock", () => /lock/.test(log(h)))
    assert.match(log(h), /wl-copy --clear\n[^]*--primary --clear\ncliphist wipe/)
    assert.equal(run(h, "privacy.py", "panic", "go").code, 0, "twice"); s = state(h); assert.equal(s.mic_muted, true); assert.deepEqual(s.panic.muted, ["desk"])
    assert.equal(run(h, "privacy.py", "panic", "clear").code, 0)
    assert.equal(state(h).panic, null); assert.equal(readFileSync(join(h, "mic1"), "utf8"), ""); assert.match(readFileSync(join(h, "mic2"), "utf8"), /MUTED/, "muted before, so it stays muted")
    rmSync(join(h, "mic1")); assert.equal(state(h).mic_muted, null); assert.equal(run(h, "privacy.py", "mic").code, 1)

    put(join(h, "dots/settings.json"), '{"idle":{"lock":120},"sounds":{"volume":20}}'); mkdirSync(join(h, ".config/hypr"), { recursive: true }); symlinkSync(join(h, "dots/settings.json"), join(h, settings))
    assert.equal(run(h, "privacy.py", "pref", "lock_sound", "false").code, 0); run(h, "privacy.py", "pref", "clear_on_lock", "true")
    assert.deepEqual(JSON.parse(readFileSync(join(h, settings), "utf8")), { idle: { lock: 120 }, sounds: { volume: 20, lock: false }, clipboard: { clear_on_lock: true } })
    assert.ok(lstatSync(join(h, settings)).isSymbolicLink())
    put(join(h, "log"), ""); run(h, "sound.sh", "lock"); assert.equal(log(h), "", "off")
    run(h, "privacy.py", "pref", "lock_sound", "true"); run(h, "sound.sh", "lock"); assert.match(log(h), /pw-play --volume 0\.2 .*lock\.wav/)
    put(join(h, settings), "{broken"); const bad = run(h, "privacy.py", "pref", "share_mode", "false")
    assert.equal(bad.code, 1); assert.match(bad.err, /cannot be read/); assert.equal(readFileSync(join(h, settings), "utf8"), "{broken")
    for (const a of [["pref", "other", "true"], ["pref", "share_mode", "x"], ["panic"], ["panic", "x"], []]) assert.equal(run(h, "privacy.py", ...a).code, 2, a.join(" "))
}
{   // helpers of the user's own
    const h = home("own"), say = 'echo "own $0 $*"\n'
    put(join(h, ".config/hypr/backends/privacy-backend.py"), 'import sys\nprint("own", *sys.argv[1:])\n')
    put(join(h, ".config/hypr/scripts/panic.sh"), "#!/bin/bash\n" + say, 0o755); put(join(h, ".config/hypr/scripts/sound.sh"), "#!/bin/bash\n" + say, 0o755)
    assert.equal(run(h, "privacy.py", "state").out, "own state"); assert.equal(run(h, "privacy.py", "cam", "off").out, "own cam off")
    assert.match(run(h, "privacy.py", "panic", "clear").out, /panic\.sh clear$/); assert.match(run(h, "sound.sh", "unlock").out, /sound\.sh unlock$/)
    assert.equal(run(h, "privacy.py", "pref", "share_mode", "false").code, 0); assert.equal(JSON.parse(readFileSync(join(h, settings), "utf8")).privacy.share_mode, false)
}
{   // workspace setups
    const h = home("setups"); assert.deepEqual(JSON.parse(run(h, "setups.py", "list").out), []); assert.equal(run(h, "setups.py", "code").code, 1)
    stub("hyprctl", `echo "hyprctl $*" >> "$HOME/log"; case "$*" in *clients*) cat "$HOME/clients" ;; *getoption*) echo '{"int":1}' ;; esac`)
    put(join(h, "clients"), JSON.stringify([{ address: "0x1", class: "Zed", title: "a", workspace: { id: 1 } }, { address: "0x2", class: "other", title: "b", workspace: { id: 2 } }]))
    put(join(h, ".config/hypr/setups.json"), JSON.stringify({ setups: [{ id: "code", name: "Code", modes: ["focus", "game", "odd"], groups: [{ apps: [{ name: "Editor", cmd: "zed", match: { class: "zed" } }] }] }] }))
    assert.equal(JSON.parse(run(h, "setups.py", "list").out)[0].id, "code")
    const r = run(h, "setups.py", "code"); assert.equal(r.code, 0, r.err)
    assert.match(log(h), /workspace="special:setuphold"[^]*workspace="1", follow=false, window="address:0x1"[^]*force_split = 1/)
    assert.match(log(h), /call context set focus\n[^]*call context set gaming\n$/)
    assert.equal(run(h, "setups.py", "none").code, 1)
}
console.log("privacy-check: ok")
