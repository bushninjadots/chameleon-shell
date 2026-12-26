#!/usr/bin/env node
// games-check — which windows count as games (services/games/GameRules.js), what a full-screen game pauses
// (ContextRules.paused), the layout.games rules, and the rescue command (tools/rescue.sh) against stand-in programs.
// Run: node tools/games-check.mjs
import assert from "node:assert/strict"
import { spawn, spawnSync } from "node:child_process"
import { chmodSync, copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { createServer } from "node:net"
import { tmpdir } from "node:os"
import { join } from "node:path"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = src => { const c = vm.createContext({}); vm.runInContext(src.replace(/^\.(pragma|import).*$/gm, ""), c); return c }
const G = load(read("services/games/GameRules.js")), C = load(read("services/ContextRules.js")), L = load(read("services/ContextLogic.js")), V = load(validatorSource())

const game = { categories: ["Game", "ActionGame"] }
for (const c of ["steam_app_1086940", "gamescope", "Minecraft* 1.21.4", "minecraft 1.8", "bg3.exe"]) assert.ok(G.isGame(c, [], null), c)
for (const c of ["", "firefox", "notepad.exe", "steam", "minecraft-launcher"]) assert.ok(!G.isGame(c, [], null), c)
assert.ok(G.isGame("supertuxkart", [], game), "an installed game")
assert.ok(!G.isGame("steam", [], game), "Steam itself is filed under Games but is a launcher")
for (const c of ["com.vysp3r.ProtonPlus", "io.github.Faugus.faugus-launcher", "ludusavi"]) assert.ok(G.isLauncher(c) && !G.isGame(c, [], game), c + " looks after games, but is none")
assert.ok(G.isGame("MyGame", ["mygame"], null), "added by hand")
const win = (o, mine = [], e = null) => G.isFullGame({ class: "eldenring.exe", fullscreen: 2, ...o }, mine, e)
assert.ok(win({}) && win({ fullscreen: 3 }))
assert.ok(!win({ fullscreen: 1 }), "maximised is not full screen")
assert.ok(!win({ fullscreen: 0 }) && !win({ class: "firefox" }) && !win({ class: "heroic" }))
assert.ok(win({ class: "x", contentType: "game" }))
assert.deepEqual(Array.from(G.clean([" Foo ", "foo", 3, "", "Bar.desktop"])), ["foo", "bar"])
assert.equal(L.detect({ class: "x" }, false, false, false, { game: true }), "gaming")
assert.equal(L.detect({ class: "x" }, false, false, false, { game: true, screenSharing: true }), "presentation")

for (const p of ["off", "normal", "coding", "battery"]) {
    const fx = C.effects(p, {}, true), on = C.paused(fx)
    assert.ok(on.lowMotion && on.suspendOverlays && on.suspendInkBackdrop && on.pollScale >= 2, p)
    assert.equal(on.quietToasts, fx.quietToasts, "notifications keep the profile's own rules")
    assert.equal(on.suspendHyprFx, fx.suspendHyprFx, "Hyprland's options are left alone")
}
assert.equal(C.paused(C.effects("battery")).pollScale, 3)

assert.equal(V.checkValue("layout", "games", { pause: false, apps: ["a"] }), "")
for (const [k, v] of [["games.pause", 1], ["games.apps", "a"], ["games.apps", [1]], ["games.apps", [""]], ["games", []]]) assert.notEqual(V.checkValue("layout", k, v), "", k)

// ── rescue.sh, in a copy so it can never touch a real shell or lock ──
const dir = mkdtempSync(join(tmpdir(), "rescue-")), kids = []
const alive = p => { try { process.kill(p.pid, 0); return p.exitCode === null && p.signalCode === null } catch { return false } }
const wait = ms => new Promise(r => setTimeout(r, ms))
let server
try {
    const bin = join(dir, "bin"), run = join(dir, "run"), inst = join(run, "hypr", "abc"), log = join(dir, "log")
    for (const d of [bin, inst, join(dir, "tools"), join(dir, "lock"), join(dir, "home")]) mkdirSync(d, { recursive: true })
    copyFileSync(new URL("rescue.sh", import.meta.url), join(dir, "tools/rescue.sh"))
    writeFileSync(join(dir, "lock/shell.qml"), ""); writeFileSync(log, "")
    const exe = (f, body) => { writeFileSync(f, "#!/usr/bin/env bash\n" + body + "\n"); chmodSync(f, 0o755) }
    exe(join(bin, "systemctl"), `echo "systemctl $*" >> "${log}"\n[[ "$2" != is-active ]] || { cat "${dir}/state" 2>/dev/null || echo active; }`)
    exe(join(bin, "journalctl"), "echo 'last words'")
    // like Hyprland: refuses while the lock screen is still there
    exe(join(bin, "hyprctl"), `echo "hyprctl $HYPRLAND_INSTANCE_SIGNATURE $*" >> "${log}"\nif pgrep -f "${dir}/lock/shell.qml" >/dev/null; then echo "error: session is locked with a client, refusing to unlock"; else echo ok; fi`)
    exe(join(bin, "pgrep"), `[[ "\${!#}" != hyprlock ]] || exit 1\nexec ${spawnSync("bash", ["-c", "command -v pgrep"], { encoding: "utf8" }).stdout.trim()} "$@"`)
    exe(join(bin, "quickshell"), "trap '' TERM; while sleep 0.1; do :; done")          // a stuck lock: ignores a polite request
    exe(join(dir, "tools/lock.sh"), "while sleep 0.1; do :; done")
    server = createServer().listen(join(inst, ".socket.sock"))
    writeFileSync(join(inst, "hyprland.lock"), process.pid + "\nwayland-1\n")
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, XDG_RUNTIME_DIR: run, HOME: join(dir, "home") }
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const sh = (...a) => spawnSync(join(dir, "tools/rescue.sh"), a, { env, encoding: "utf8", input: "" })
    // -e: hand back the command's own exit code; the answer is typed into a real terminal
    const typed = (answer, ...a) => new Promise(done => {
        const p = spawn("script", ["-qec", [join(dir, "tools/rescue.sh"), ...a].join(" "), "/dev/null"], { env }); let out = ""
        p.stdout.on("data", d => out += d); p.on("close", code => done({ code, out })); setTimeout(() => p.stdin.write(answer + "\n"), 300)
    })
    const took = () => { const t = readFileSync(log, "utf8"); writeFileSync(log, ""); return t }

    assert.equal(sh("restart").status, 0)
    let t = took()
    assert.ok(t.includes("restart chameleon.service") && !t.includes("set-environment CHAMELEON_SAFE_MODE=1\n"), t)
    assert.equal(sh("safe").status, 0)
    t = took()
    assert.match(t, /[^n]set-environment CHAMELEON_SAFE_MODE=1[\s\S]*restart chameleon[\s\S]*unset-environment CHAMELEON_SAFE_MODE/)
    writeFileSync(join(dir, "state"), "failed\n")
    const bad = sh("restart")
    assert.ok(bad.status === 1 && bad.stdout.includes("last words") && bad.stdout.includes(" safe"), bad.stdout)
    rmSync(join(dir, "state")); took()

    const guard = spawn(join(dir, "tools/lock.sh"), [], { env }), lock = spawn(join(bin, "quickshell"), ["-n", "-p", join(dir, "lock/shell.qml")], { env })
    const editor = spawn("bash", ["-c", "while sleep 0.1; do :; done", "x", "note about " + join(dir, "lock/shell.qml")], { env })
    kids.push(guard, lock, editor); await wait(300)
    assert.match(sh("status").stdout, /Lock screen: up[\s\S]*Hyprland: running/)
    assert.equal(sh("unlock").status, 1, "never without a terminal")
    assert.equal((await typed("no", "unlock")).code, 1)
    assert.ok(alive(guard) && alive(lock) && !took().includes("clear_crashed"), "nothing happens without a yes")
    editor.kill("SIGKILL"); await wait(100)
    const r = await typed("yes", "unlock"); await wait(100)
    assert.equal(r.code, 0, r.out)
    assert.ok(!alive(guard) && !alive(lock), "both ended")
    t = took()
    assert.ok(t.includes("hyprctl abc eval hl.clear_crashed_lockscreen()") && t.includes("restart chameleon.service"), t)
    assert.match(sh("status").stdout, /Lock screen: not running/)

    assert.equal(sh("install").status, 0)
    assert.ok(existsSync(join(dir, "home/.local/bin/chameleon-rescue")))
    assert.equal(sh("nonsense").status, 2)
} finally {
    for (const k of kids) try { k.kill("SIGKILL") } catch {}
    server?.close(); rmSync(dir, { recursive: true, force: true })
}
console.log("games-check: ok")
