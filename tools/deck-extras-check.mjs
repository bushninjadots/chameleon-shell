#!/usr/bin/env node
// deck-extras-check — the Command Deck's extras: changing a shortcut (tools/deck-keys.py and DeckRank.pressed), your own
// chains (tools/deck-chain.py, DeckAuto.js), keys for a row, the drawn keyboard (DeckBoard.js), History (tools/deck-log.py), the shortcuts of the app in front (deck-scan.py app_keys, deck-press.sh) and
// tools/update-shell.sh. A stand-in Hyprland and throwaway homes; nothing of yours is read or changed.
// Run: node tools/deck-extras-check.mjs   (exit 1 on any failure)
import assert from "node:assert/strict"
import { execFileSync, spawnSync } from "node:child_process"
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "deck-extras-"))
const R = {}
vm.runInNewContext(readFileSync(join(root, "services/deck/DeckRank.js"), "utf8").replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(R, { rank, pressed, holder, chainItem, stepOf, slugOf, tag, runItem, glyph, tip, giveable, seesScreen })", { R, Math, Object, String, Date })
const lib = (file, names) => { const out = {}; vm.runInNewContext(readFileSync(join(root, file), "utf8").replace(/^\.pragma library\s*$/m, "") + `\n;Object.assign(out, { ${names} })`, { out, Math, Object, String, Number }); return out }
const A = lib("services/deck/DeckAuto.js", "clock, due, says, timed, dayOf"), B = lib("services/deck/DeckBoard.js", "ROWS, MEDIA, MORE, caps, combo, drawn")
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
if cmd == "binds": print("" if os.path.exists(D + "/silent") else open(F).read())
elif cmd == "reload": open(F, "w").write(open(D + "/config.json").read()); open(D + "/reloads", "a").write("x")
elif cmd in ("activewindow", "clients"): print(open(D + "/" + cmd + ".json").read() if os.path.exists(D + "/" + cmd + ".json") else "{}")
elif cmd == "eval" and os.path.exists(D + "/deaf"): open(D + "/silent", "w")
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
    for key, run, name in re.findall(r"hl\\.bind\\(\\[==\\[([^\\]]*)\\]==\\], hl\\.dsp\\.exec_cmd\\(\\[==\\[(.*?)\\]==\\]\\), \\{ description = \\[==\\[(.*?)\\]==\\] \\}\\)", lua):
        mask, key = parse(key)
        if key != "nope": rows.append(dict(modmask=mask, key=key, dispatcher="__lua", arg="99", runs=run, submap="", description=name))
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

    const rowsOf = () => JSON.parse(execFileSync("python3", ["-c", "import json, runpy; print(json.dumps(runpy.run_path('tools/deck-scan.py')['keys']()))"], { cwd: root, env, encoding: "utf8" }))
    test("a command gets its own keys, keeps them after a reload, and lets them go", () => {
        start()
        const argv = ["/t/deck-run.sh", "--log", "cmd.log", "git log", "term", "git log -n $argv[1]", "it's 3"]
        assert.equal(keys("give", "cmd.log", "git log", "64:e", ...argv).error, "taken")
        assert.deepEqual(keys("give", "cmd.log", "git log", "64:j", ...argv), { ok: true })
        assert.equal(binds().find(b => b.description === "Deck: git log").runs, `/t/deck-run.sh --log cmd.log 'git log' term 'git log -n $argv[1]' 'it'"'"'s 3'`)
        const row = rowsOf().find(r => r.own === "cmd.log")
        assert.deepEqual([row.keys, row.group, row.name, row.argv], [["SUPER+J"], "KEYS // YOUR OWN", "git log", argv])
        assert.equal(plain(R.stepOf(row, {}, "/t")).run, "git log -n 'it\\'s 3'")
        spawnSync("hyprctl", ["reload"], { env }); assert.equal(now()["Deck: git log"], undefined)
        assert.deepEqual(keys("apply"), { ok: true }); assert.equal(now()["Deck: git log"], "64:j")
        assert.deepEqual(keys("give", "cmd.log", "git log", "64:k", ...argv), { ok: true }); assert.equal(binds().filter(b => b.description === "Deck: git log").length, 1)
        assert.deepEqual(keys("move", "Deck: git log", "64:k", "64:b", "swap"), { ok: true })
        assert.deepEqual([keys("list").own[0].to, now()["Apps: Browser"]], ["64:b", "64:k"])
        assert.deepEqual(keys("list").moves.map(m => m.desc), ["Apps: Browser"])
        spawnSync("hyprctl", ["reload"], { env }); assert.deepEqual(keys("apply"), { ok: true }, readFileSync(join(dir, "evals"), "utf8").split("\n").slice(-2).join() + JSON.stringify(binds())); assert.deepEqual([now()["Deck: git log"], now()["Apps: Browser"]], ["64:b", "64:k"])
        assert.deepEqual(keys("take", "cmd.log"), { ok: true }); assert.equal(now()["Deck: git log"], undefined); assert.deepEqual(keys("list").own, [])
        assert.equal(binds().length, config.length)
    })
    test("keys that your settings took meanwhile are not given twice", () => {
        start(); keys("give", "a", "A", "64:j", "true")
        writeFileSync(join(dir, "binds.json"), JSON.stringify([...config, bind(64, "J", 20, "Apps: New")]))
        assert.deepEqual(keys("apply"), { ok: true }); assert.equal(now()["Deck: A"], undefined); assert.equal(keys("list").own.length, 1)
        assert.equal(keys("give", "b", "B", "64:nope", "true").error, "refused"); start()
    })
    test("a Hyprland that gives no answer costs nobody their changed shortcuts", () => {
        const saved = [{ desc: "Apps: Files", from: "64:e", to: "65:y" }]
        writeFileSync(join(state, "deck-keys.json"), JSON.stringify({ moves: saved })); writeFileSync(join(dir, "deaf"), "")
        assert.equal(keys("apply").error, "hyprland")
        for (const f of ["deaf", "silent"]) rmSync(join(dir, f))
        assert.deepEqual(keys("list").moves, saved); assert.deepEqual(keys("apply"), { ok: true }); assert.equal(now()["Apps: Files"], "65:y"); start()
    })
    test("a key on the drawn keyboard is the key you press", () => {
        const caps = B.caps([B.MEDIA, ...B.ROWS, B.MORE]).filter(c => !c.mod)
        const press = { "/": [0x2f, 61], ENTER: [0x01000004, 36], J: [0x4a, 44], "7": [0x37, 16], "\\": [0x5c, 51], "\`": [0x60, 49], LEFT: [0x01000012, 113], ESCAPE: [0x01000000, 9], SPACE: [0x20, 65], DELETE: [0x01000007, 119] }
        for (const [id, [key, scan]] of Object.entries(press)) assert.deepEqual(plain(B.combo("SUPER", id)), plain(R.pressed(key, 0x10000000, scan)), id)
        for (const c of caps) assert.ok(/^(LMB|RMB|WHEEL)/.test(c.id) ? B.combo("SUPER", c.id).error : /^64:[a-z0-9]+$/.test(B.combo("SUPER", c.id).raw), c.id)
        assert.equal(B.combo("SUPER+SHIFT", "S").raw, "65:s"); assert.equal(B.combo("", "S").error, "modifier"); assert.equal(B.combo("", "MUTE").raw, "0:xf86audiomute")
        assert.ok(B.drawn("SUPER+SHIFT+S")); assert.ok(!B.drawn("SUPER+F5")); assert.ok(!B.drawn(""))
        for (let r = 0; r < 5; r++) assert.equal(B.ROWS[r].reduce((w, k) => w + k[1], 0), 15)
    })

    // History
    const log = (mode, command, ...args) => spawnSync(join(root, "tools/deck-run.sh"), ["--log", "cmd.x", "My row", mode, command, ...args], { env, encoding: "utf8" })
    const runs = () => JSON.parse(readFileSync(join(state, "deck-runs.json"))).runs
    script(join(bin, "fish"), '#!/usr/bin/env python3\nimport os, sys\na = [x for x in sys.argv[3:] if x != "--"]\nc = sys.argv[2]\nif c == "command $argv": os.execvp(a[0], a)\nos.execvp("sh", ["sh", "-c", c.replace("$argv[1]", "\\"$1\\""), "sh"] + a)\n')
    test("what you run is noted with its result, and its output still arrives", () => {
        const good = log("watch", "echo hello $argv[1]", "a b"), bad = log("watch", "echo oops; exit 3")
        assert.deepEqual([good.status, good.stdout.trim(), bad.status], [0, "hello a b", 3])
        const [last, first] = runs()
        assert.deepEqual([first.id, first.name, first.code, first.out, first.args], ["cmd.x", "My row", 0, ["hello a b"], ["a b"]])
        assert.deepEqual([last.code, last.out], [3, ["oops"]])
        assert.equal(statSync(join(state, "deck-runs.json")).mode & 0o777, 0o600)
        for (let i = 0; i < 42; i++) if (runs().length < 40) log("watch", "true")
        log("watch", "true"); assert.equal(runs().length, 40)
    })
    test("stopping a run stops the command too", () => {
        const out = execFileSync("bash", ["-c", `"${join(root, "tools/deck-run.sh")}" --log a A watch "echo go; exec sleep 47.31" & p=$!; sleep 0.8; kill $p; wait $p; echo "rc $?"; sleep 0.3; pgrep -f "^sleep 47[.]31" || echo gone`], { env, encoding: "utf8" })
        assert.match(out, /rc 143[\s\S]*gone/); assert.equal(runs()[0].code, 143)
    })
    test("History is its own list and runs a row again the same way", () => {
        const at = new Date(2026, 11, 27, 9, 5).getTime() / 1000, item = R.runItem({ id: "cmd.log", name: "git log", command: "git log -n $argv[1]", args: ["3"], mode: "term", at, took: 75, code: 1, out: ["x"] }, new Date(2026, 11, 28, 1, 0).getTime())
        assert.deepEqual([item.group, item.blurb, item.run, R.tag(item)], ["Yesterday", "09:05 · 1 min   git log -n '3'", "git log -n '3'", "[!] FAILED"])
        assert.deepEqual(plain(item.rerun), { id: "cmd.log", command: "git log -n $argv[1]", args: ["3"], mode: "term" })
        const tool = { id: "t", kind: "cmd", tab: "TOOLS", group: "Git", name: "git log", run: "git log" }
        assert.deepEqual(plain(R.rank([tool, item], "git", "TOOLS", {}, 0).map(r => r.item.id)), ["t"])
        assert.deepEqual(plain(R.rank([tool, item], "git", "HISTORY", {}, 0).map(r => r.item.id)), [item.id])
        assert.ok(!R.giveable(item)); assert.ok(R.giveable(tool)); assert.ok(R.seesScreen({ name: "x", run: "grim -g a" }))
    })
    test("a chain starts at its time once, and at login once", () => {
        const c = (id, auto, work) => ({ id, name: id, steps: [], auto, work }), ids = (list, date, ran, session) => plain(A.due(list, date, ran, session || "s1").map(x => x.id))
        const mon = (h, m) => new Date(2026, 11, 28, h, m), sat = new Date(2026, 11, 26, 8, 31), at = c("a", "08:30"), work = c("w", "08:30", true), log = c("l", "login"), hand = c("h", "")
        assert.deepEqual(ids([at, work, hand], mon(8, 29), {}), []); assert.deepEqual(ids([at, work, hand], mon(8, 30), {}), ["a", "w"])
        assert.deepEqual(ids([at], mon(8, 35), {}), ["a"]); assert.deepEqual(ids([at], mon(8, 36), {}), [], "a late start does not catch up")
        assert.deepEqual(ids([at], mon(8, 31), { a: "2026-12-28" }), []); assert.deepEqual(ids([at], mon(8, 31), { a: "2026-12-27" }), ["a"])
        assert.deepEqual(ids([at, work], sat, {}), ["a"])
        assert.deepEqual(ids([log], mon(1, 0), {}), ["l"]); assert.deepEqual(ids([log], mon(1, 0), { l: "login:s1" }), []); assert.deepEqual(ids([log], mon(1, 0), { l: "login:s1" }, "s2"), ["l"])
        assert.deepEqual(["8:5", "8:05", "0830", "8", "24:00", "07.60", "x"].map(A.clock), ["", "08:05", "08:30", "08:00", "", "", ""])
        assert.equal(A.says(work), "weekdays at 08:30"); assert.ok(A.timed([log, at]) && !A.timed([log, hand]))
        assert.match(R.chainItem({ ...at, steps: [{ name: "x", run: "x" }] }, "/t", A.says(at)).blurb, /^every day at 08:30 · 1 step: x/)
    })
    test("a tip names the keys the third time, not every time", () => {
        const items = [{ id: "k", kind: "key", name: "Files", keys: ["SUPER+E"] }, { id: "o", kind: "key", name: "git log", keys: ["SUPER+J"], own: "c" }]
        const say = (it, n) => R.tip(items, it, n)
        assert.deepEqual([1, 2, 3, 4, 10, 30, 31].map(n => say(items[0], n)), ["", "", "SUPER + E", "", "SUPER + E", "SUPER + E", ""])
        assert.equal(say({ id: "c", kind: "cmd", name: "git log" }, 3), "SUPER + J"); assert.equal(say({ id: "i", kind: "ipc", name: "files" }, 3), "SUPER + E"); assert.equal(say({ id: "x", kind: "cmd", name: "files" }, 3), "")
    })
    test("every row's line icon exists", () => {
        const icons = readFileSync(join(root, "components/LineIcon.qml"), "utf8"), rank = readFileSync(join(root, "services/deck/DeckRank.js"), "utf8")
        const names = [...rank.matchAll(/\/i, "(\w+)"\]/g)].map(m => m[1]); assert.ok(names.length > 30)
        for (const g of [...names, "plus", "check", "close", "lines"]) assert.ok(new RegExp(`\\b${g}\\b`).test(icons), g)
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
        writeFileSync(join(home, ".config/kitty/kitty.conf"), "map ctrl+t new_tab\nmap ctrl+shift+q no_op\nmap kitty_mod+equal change_font_size all +2.0\nmap kitty_mod+plus next_tab\nmap ctrl++ previous_tab\n")
        front({ class: "kitty", title: "~", pid: 1, address: "0x1" })
        const rows = scan(), at = does => (rows.find(r => r.name === does) || { keys: [] }).keys[0]
        assert.equal(at("Close the tab"), undefined); assert.equal(at("Bigger text"), "CTRL+SHIFT+=")
        assert.ok(rows.some(r => r.name === "New tab" && r.keys[0] === "CTRL+T"))
        for (const [does, combo] of [["Next tab", "CTRL+SHIFT+PLUS"], ["Tab before", "CTRL+PLUS"]]) assert.ok(rows.some(r => r.name === does && r.keys[0] === combo), does)
        assert.equal(spawnSync(join(root, "tools/deck-press.sh"), ["CTRL+PLUS", "0x1"], { env }).status, 0); assert.match(readFileSync(join(dir, "evals"), "utf8"), /mods = "CTRL", key = "plus"/)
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
