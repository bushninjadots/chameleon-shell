#!/usr/bin/env node
// deck-extras-check — the Command Deck's extras: changing a shortcut (tools/deck-keys.py and DeckRank.pressed), your own
// chains (tools/deck-chain.py), the shortcuts of the app in front (deck-scan.py app_keys, deck-press.sh) and
// tools/update-shell.sh. A stand-in Hyprland and throwaway homes; nothing of yours is read or changed.
// Run: node tools/deck-extras-check.mjs   (exit 1 on any failure)
import assert from "node:assert/strict"
import { execFileSync, spawnSync } from "node:child_process"
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "deck-extras-"))
const R = {}
vm.runInNewContext(readFileSync(join(root, "services/deck/DeckRank.js"), "utf8").replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(R, { rank, pressed, holder, chainItem, stepOf, slugOf, tag })", { R, Math, Object, String })
const script = (path, text) => { writeFileSync(path, text); chmodSync(path, 0o755) }
const plain = x => JSON.parse(JSON.stringify(x))
let n = 0
const test = (name, fn) => { fn(); n++; console.log("ok   " + name) }

try {
    const bin = join(dir, "bin"), home = join(dir, "home"), state = join(home, ".local/state/chameleon")
    mkdirSync(bin); mkdirSync(state, { recursive: true })
    const env = { ...process.env, HOME: home, PATH: bin + ":" + process.env.PATH, XDG_STATE_HOME: "", STAND_IN: dir }

    // a stand-in for Hyprland's Lua binds: it understands what deck-keys.py sends, and forgets it all on reload
    script(join(bin, "hyprctl"), `#!/usr/bin/env python3
import json, os, re, sys
D = os.environ["STAND_IN"]; F = D + "/binds.json"
BITS = {"SUPER": 64, "CTRL": 4, "ALT": 8, "SHIFT": 1}
def parse(text):
    parts = [p.strip() for p in text.split("+")]
    return sum(BITS[p] for p in parts[:-1]), parts[-1].lower()
cmd = sys.argv[1]
if cmd == "binds": print(open(F).read())
elif cmd == "reload": open(F, "w").write(open(D + "/config.json").read()); open(D + "/reloads", "a").write("x")
elif cmd in ("activewindow", "clients"): print(open(D + "/" + cmd + ".json").read() if os.path.exists(D + "/" + cmd + ".json") else "{}")
elif cmd == "eval":
    open(D + "/evals", "a").write(sys.argv[2] + "\\n")
    rows, lua = json.load(open(F)), sys.argv[2]
    slots = {int(a): b for a, b in re.findall(r"h\\[(\\d+)\\] = R\\[(\\d+)\\]", lua)}
    for key in re.findall(r"hl\\.unbind\\(\\[==\\[(.*?)\\]==\\]\\)", lua):
        rows = [r for r in rows if (r["modmask"], r["key"].lower()) != parse(key)]
    for key, slot, opts in re.findall(r"hl\\.bind\\(\\[==\\[(.*?)\\]==\\], h\\[(\\d+)\\], \\{(.*?)\\}\\)", lua):
        mask, name = parse(key)
        if name == "nope": continue
        got = re.search(r"description = \\[==\\[(.*?)\\]==\\]", opts)
        rows.append(dict(modmask=mask, key=name, dispatcher="__lua", arg=slots[int(slot)], submap="", locked="locked = true" in opts,
                         repeat="repeating = true" in opts, description=got.group(1) if got else ""))
    open(F, "w").write(json.dumps(rows))
`)
    const bind = (modmask, key, arg, description, more) => ({ modmask, key, dispatcher: "__lua", arg: String(arg), description, submap: "", locked: false, repeat: false, ...more })
    const config = [bind(64, "E", 5, "Apps: Files"), bind(64, "B", 6, "Apps: Browser"), bind(64, "slash", 7, "Chameleon: Shortcuts"), bind(64, "left", 8, ""),
        bind(0, "XF86AudioRaiseVolume", 9, "Media: Louder", { locked: true, repeat: true }), bind(64, "mouse:272", 10, "Windows: Drag", { mouse: true }), bind(64, "R", 11, "Windows: Resize", { submap: "resize" })]
    const start = () => { for (const f of ["config", "binds"]) writeFileSync(join(dir, f + ".json"), JSON.stringify(config)); rmSync(join(state, "deck-keys.json"), { force: true }) }
    const keys = (...args) => JSON.parse(spawnSync("python3", ["-I", join(root, "tools/deck-keys.py"), ...args], { env, encoding: "utf8" }).stdout)
    const now = () => Object.fromEntries(JSON.parse(readFileSync(join(dir, "binds.json"))).map(b => [b.description || "slot " + b.arg, b.modmask + ":" + b.key.toLowerCase()]))
    const binds = () => JSON.parse(readFileSync(join(dir, "binds.json")))

    start()
    test("a shortcut moves to free keys and keeps its function and settings", () => {
        assert.deepEqual(keys("move", "Media: Louder", "0:xf86audioraisevolume", "64:code:61"), { ok: true })
        const b = binds().find(b => b.description === "Media: Louder")
        assert.deepEqual([b.modmask, b.key, b.arg, b.locked, b.repeat], [64, "code:61", "9", true, true])
        assert.equal(binds().length, config.length)
    })
    test("keys in use are refused, or swapped when asked", () => {
        assert.equal(keys("move", "Apps: Files", "64:e", "64:b").error, "taken")
        assert.equal(now()["Apps: Files"], "64:e")
        assert.deepEqual(keys("move", "Apps: Files", "64:e", "64:b", "swap"), { ok: true })
        assert.deepEqual([now()["Apps: Files"], now()["Apps: Browser"]], ["64:b", "64:e"])
    })
    test("a reload of Hyprland brings the old keys, and apply the new ones", () => {
        spawnSync("hyprctl", ["reload"], { env })
        assert.equal(now()["Apps: Files"], "64:e")
        assert.deepEqual(keys("apply"), { ok: true })
        assert.deepEqual([now()["Apps: Files"], now()["Apps: Browser"], now()["Media: Louder"]], ["64:b", "64:e", "64:code:61"])
        const before = readFileSync(join(dir, "evals"), "utf8")
        assert.deepEqual(keys("apply"), { ok: true })
        assert.equal(readFileSync(join(dir, "evals"), "utf8"), before, "a second apply changes nothing")
    })
    test("moving on keeps one entry, from the keys in the settings", () => {
        keys("move", "Apps: Files", "64:b", "65:y")
        assert.deepEqual(keys("list").moves.find(m => m.desc === "Apps: Files"), { desc: "Apps: Files", from: "64:e", to: "65:y" })
    })
    test("going back takes along whoever has the old keys", () => {
        assert.deepEqual(keys("reset", "Apps: Files"), { ok: true })
        assert.deepEqual([now()["Apps: Files"], now()["Apps: Browser"]], ["64:e", "64:b"])
        assert.deepEqual(keys("list").moves.map(m => m.desc), ["Media: Louder"])
    })
    test("a bind without a name moves too", () => {
        assert.deepEqual(keys("move", "", "64:left", "68:f5"), { ok: true })
        assert.equal(now()["slot 8"], "68:f5")
    })
    test("what Hyprland does not take is undone and not saved", () => {
        start()
        assert.equal(keys("move", "Apps: Files", "64:e", "64:nope").error, "refused")
        assert.equal(now()["Apps: Files"], "64:e")
        assert.deepEqual(keys("list").moves, [])
    })
    test("a saved change that stopped working is dropped, so a reload can't go round in circles", () => {
        writeFileSync(join(state, "deck-keys.json"), JSON.stringify({ moves: [{ desc: "Apps: Files", from: "64:e", to: "64:nope" }] }))
        assert.equal(keys("apply").error, "refused")
        assert.deepEqual(keys("list").moves, [])
        assert.equal(now()["Apps: Files"], "64:e")
    })
    test("mouse binds, modes, unknown and odd keys are refused before anything is sent", () => {
        start(); rmSync(join(dir, "evals"), { force: true })
        assert.equal(keys("move", "Windows: Drag", "64:mouse:272", "64:x").error, "mouse")
        assert.equal(keys("move", "Windows: Resize", "64:r", "64:x").error, "submap")
        assert.equal(keys("move", "Nobody", "64:e", "64:x").error, "gone")
        assert.equal(keys("move", "Apps: Files", "64:e", "64:x]==] os.exit()").error, "key")
        assert.ok(!existsSync(join(dir, "evals")))
    })
    test("the deck shows the new keys and the ones in the settings", () => {
        start(); keys("move", "Apps: Files", "64:e", "65:slash")
        const rows = JSON.parse(execFileSync("python3", ["-c", "import json, runpy; print(json.dumps(runpy.run_path('tools/deck-scan.py')['keys']()))"], { cwd: root, env, encoding: "utf8" }))
        const files = rows.find(r => r.id === "key.apps-files")
        assert.deepEqual([files.keys, files.combos, files.was], [["SUPER+SHIFT+/"], ["65:slash"], "SUPER+E"])
        assert.ok(rows.some(r => r.id === "key.no-description-super-left"), "a Lua bind without a name is called by its keys")
        assert.equal(R.holder(rows, { raw: "65:code:61", label: "SUPER+SHIFT+/" }).raw, "65:slash")
        assert.equal(R.holder(rows, { raw: "64:e", label: "SUPER+E" }), null)
    })

    const SUPER = 0x10000000, SHIFT = 0x02000000, CTRL = 0x04000000
    test("pressed keys become what Hyprland writes", () => {
        const raw = (...a) => { const p = R.pressed(...a); return p && (p.raw ? p.raw + " " + p.label : "[" + p.error + "]") }
        assert.equal(raw(0x45, SUPER, 26), "64:e SUPER+E")
        assert.equal(raw(0x2f, SUPER, 61), "64:slash SUPER+/")
        assert.equal(raw(0x3f, SUPER | SHIFT, 61), "65:code:61 SUPER+SHIFT+/")
        assert.equal(raw(0x21, SUPER | SHIFT, 10), "65:1 SUPER+SHIFT+1")
        assert.equal(raw(0x30, SUPER, 19), "64:0 SUPER+0")
        assert.equal(raw(0x01000034, 0, 71), "0:f5 F5")
        assert.equal(raw(0x01000014, CTRL | 0x08000000, 114), "12:right CTRL+ALT+RIGHT")
        assert.equal(raw(0x01000022, SUPER, 133), null)
        assert.equal(raw(0x45, 0, 26), "[modifier]")
        assert.equal(raw(0x45, SHIFT, 26), "[modifier]")
    })

    // chains
    script(join(bin, "fish"), '#!/bin/sh\nshift; exec sh -c "$@"\n')
    const chain = { id: "morning", name: "Morning", steps: [{ name: "one", run: "echo first" }, { name: "two", run: "exit 7" }, { name: "three", run: "echo never" }] }
    const runChain = steps => { writeFileSync(join(state, "deck-chains.json"), JSON.stringify({ chains: [{ ...chain, steps }] })); return spawnSync("python3", ["-I", join(root, "tools/deck-chain.py"), "morning"], { env, encoding: "utf8" }) }
    test("a chain runs in order and stops at the first failure", () => {
        const bad = runChain(chain.steps), good = runChain([chain.steps[0], chain.steps[2]])
        assert.equal(bad.status, 7); assert.match(bad.stdout, /first[\s\S]*Stopped: two ended with code 7\. 1 not run/); assert.doesNotMatch(bad.stdout, /never/)
        assert.equal(good.status, 0); assert.match(good.stdout, /1\/2 {2}one\nfirst\n2\/2 {2}three\nnever\nDone: Morning/)
        assert.notEqual(spawnSync("python3", ["-I", join(root, "tools/deck-chain.py"), "gone"], { env }).status, 0)
    })
    test("rows become steps, and the reasons why not", () => {
        const step = (item, values) => plain(R.stepOf(item, values, "/t"))
        assert.deepEqual(step({ kind: "cmd", name: "git log", run: "git log -n <count>", placeholders: ["count"], installed: true }, { count: "3" }), { name: "git log -n '3'", run: "git log -n '3'" })
        assert.deepEqual(step({ kind: "key", name: "It's", desc: "Apps: It's", runnable: true }), { name: "It's", run: "'/t/deck-bind.sh' 'Apps: It\\'s'" })
        assert.equal(step({ kind: "cmd", name: "x", run: "x <a>", placeholders: ["a"], installed: true }, {}).error, "fields")
        assert.equal(step({ kind: "key", name: "x", runnable: false }).error, "key")
        assert.equal(step({ kind: "cmd", chain: "c", run: "x" }).error, "chain")
        assert.equal(R.slugOf("Update everything!", ["update-everything"]), "update-everything-2")
        assert.equal(R.slugOf("日本", []), "chain")
        assert.equal(R.chainItem(chain, "/t").run, "'/t/deck-chain.py' morning")
    })

    // the app in front
    const scan = () => JSON.parse(execFileSync("python3", ["-c", "import json, runpy; print(json.dumps(runpy.run_path('tools/deck-scan.py')['app_keys']()))"], { cwd: root, env, encoding: "utf8" }))
    const front = w => writeFileSync(join(dir, "activewindow.json"), JSON.stringify(w))
    test("every app in AppKeys.json is complete and named once", () => {
        const apps = JSON.parse(readFileSync(join(root, "services/deck/AppKeys.json"))).apps, seen = new Set()
        for (const a of apps) {
            for (const m of a.match) { assert.equal(m, m.toLowerCase()); assert.ok(!seen.has(m), m); seen.add(m) }
            const combos = a.keys.map(k => k[0]); assert.equal(new Set(combos).size, combos.length, a.name)
            for (const k of a.keys) assert.ok(k.length >= 2 && k.every(x => typeof x === "string" && x), a.name)
        }
    })
    test("the browser's shortcuts come first, and Enter presses them", () => {
        front({ class: "zen", title: "Zen", pid: 1, address: "0x55aa" })
        const rows = scan()
        assert.ok(rows.length > 10 && rows.every(r => r.group === "IN ZEN BROWSER" && r.front && r.runnable))
        const other = { id: "k", kind: "key", tab: "KEYS", group: "KEYS // APPS", name: "Terminal", keys: ["SUPER+ENTER"] }
        assert.equal(R.rank([other, ...rows], "", "KEYS", { pins: ["k"] }, 0)[0].sect, "IN ZEN BROWSER")
        for (const r of rows) assert.equal(spawnSync(join(root, "tools/deck-press.sh"), [r.keys[0], r.window], { env }).status, 0, r.keys[0])
        assert.match(readFileSync(join(dir, "evals"), "utf8"), /send_shortcut\(\{ mods = "CTRL SHIFT", key = "t", window = "address:0x55aa" \}\)/)
        assert.notEqual(spawnSync(join(root, "tools/deck-press.sh"), ['CTRL+"x', "0x1"], { env }).status, 0)
        front({ class: "somethingelse", address: "0x1" }); assert.deepEqual(scan(), [])
    })
    test("kitty.conf wins over kitty's own shortcuts", () => {
        mkdirSync(join(home, ".config/kitty"), { recursive: true })
        writeFileSync(join(home, ".config/kitty/kitty.conf"), "map ctrl+t new_tab\nmap ctrl+shift+q no_op\nmap kitty_mod+equal change_font_size all +2.0\n")
        front({ class: "kitty", title: "~", pid: 1, address: "0x1" })
        const rows = scan(), at = does => (rows.find(r => r.name === does) || { keys: [] }).keys[0]
        assert.equal(at("Close the tab"), undefined); assert.equal(at("Bigger text"), "CTRL+SHIFT+=")
        assert.ok(rows.some(r => r.name === "New tab" && r.keys[0] === "CTRL+T"))
    })
    test("a program inside the terminal comes before the terminal", () => {
        script(join(dir, "nvim"), "#!/bin/sh\nsleep 20\n")
        const out = execFileSync("python3", ["-c", `
import json, os, pty, runpy, signal, time
pid, fd = pty.fork()
if pid == 0: os.execv(${JSON.stringify(join(dir, "nvim"))}, ["nvim"])
time.sleep(0.4)
json.dump({"class": "kitty", "title": "nvim", "pid": os.getpid(), "address": "0x1"}, open(${JSON.stringify(join(dir, "activewindow.json"))}, "w"))
print(json.dumps(runpy.run_path("tools/deck-scan.py")["app_keys"]()))
os.killpg(pid, signal.SIGKILL)`], { cwd: root, env, encoding: "utf8" })
        const groups = [...new Set(JSON.parse(out).map(r => r.group))]
        assert.deepEqual(groups, ["IN NEOVIM", "IN KITTY"])
        assert.equal(JSON.parse(out).find(r => r.keys[0].includes(" then ")).runnable, false)
    })

    // Update Chameleon: a pretend GitHub and a copy of it
    const git = (cwd, ...a) => execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@t", "-c", "commit.gpgsign=false", "-C", cwd, ...a], { env, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] })
    const hub = join(dir, "hub"), copy = join(dir, "copy")
    const commit = (file, text, message) => { writeFileSync(join(hub, file), text); git(hub, "add", "-A"); git(hub, "commit", "-qm", message) }
    const update = () => { rmSync(join(dir, "restarted"), { force: true }); const r = spawnSync(join(copy, "tools/update-shell.sh"), [], { env, encoding: "utf8" }); return { ...r, restarted: existsSync(join(dir, "restarted")), text: r.stdout + r.stderr } }
    mkdirSync(join(hub, "tools"), { recursive: true }); execFileSync("git", ["init", "-q", "-b", "main", hub], { env })
    cpSync(join(root, "tools/update-shell.sh"), join(hub, "tools/update-shell.sh"))
    script(join(hub, "tools/rescue.sh"), `#!/bin/sh\ntouch ${dir}/restarted\necho The shell is running.\n`)
    commit("a.txt", "1", "First"); git(dir, "clone", "-q", hub, copy)
    test("updating: nothing new means no restart", () => { const r = update(); assert.equal(r.status, 0, r.text); assert.match(r.text, /already have the newest/); assert.ok(!r.restarted) })
    test("updating: says what is new and restarts, and keeps your edits elsewhere", () => {
        writeFileSync(join(copy, "tools/rescue.sh"), readFileSync(join(copy, "tools/rescue.sh"), "utf8") + "# mine\n")
        commit("a.txt", "2", "Second thing")
        const r = update(); assert.equal(r.status, 0, r.text); assert.match(r.text, /New \(1\):\n {2}· Second thing/); assert.ok(r.restarted)
        assert.match(readFileSync(join(copy, "tools/rescue.sh"), "utf8"), /# mine/)
    })
    test("updating: edits in the way, or commits of your own, change nothing", () => {
        writeFileSync(join(copy, "a.txt"), "mine"); commit("a.txt", "3", "Third")
        let r = update(); assert.equal(r.status, 1); assert.match(r.text, /you changed files[\s\S]*a\.txt/); assert.ok(!r.restarted); assert.equal(readFileSync(join(copy, "a.txt"), "utf8"), "mine")
        git(copy, "commit", "-qam", "Mine"); r = update(); assert.equal(r.status, 1); assert.match(r.text, /commits of its own/); assert.ok(!r.restarted)
        git(copy, "switch", "-qc", "other"); r = update(); assert.equal(r.status, 1); assert.match(r.text, /is on other/)
    })
    console.log(`\nall ${n} cases pass`)
} finally { rmSync(dir, { recursive: true, force: true }) }
