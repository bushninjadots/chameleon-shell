#!/usr/bin/env node
// radio-check — what the radio panel reads from Systemma FM (services/radio/RadioLogic.js) and how it is wired up:
// socket lines, the dial's arithmetic, the portraits' dots, and that no colour, poll or browser slips in.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { createContext, runInContext } from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url)), read = p => readFileSync(join(root, p), "utf8")
const L = createContext({ qsTr: s => s })
runInContext("String.prototype.arg = function (v) { return this.replace(\"%1\", v) }", L)
runInContext(read("services/radio/RadioLogic.js").replace(/^\.pragma.*$/m, ""), L)
const plain = v => JSON.parse(JSON.stringify(v))

// ── the wire ──
assert.equal(L.parse("not json"), null)
assert.equal(L.parse("[1]"), null)
assert.equal(L.parse('{"state":5}'), null)
assert.equal(L.parse('{"other":1}'), null)
const s = L.parse('{"state":{"on":true,"f":91.4,"station":"dub"}}')
assert.equal(s.kind, "state"); assert.equal(s.data.on, true); assert.equal(s.data.vol, 0.8, "what is not sent keeps its default"); assert.deepEqual(plain(s.data.met), [])
assert.equal(L.parse('{"level":3}').data, 1, "a level is 0 to 1")
assert.equal(L.parse('{"hello":{}}'), null, "a greeting without stations is not one")
assert.equal(L.parse('{"log":[]}').kind, "log")

// ── the dial ──
const st = [{ id: "a", f: 88.1, name: "A" }, { id: "b", f: 91.4, name: "B" }]
assert.equal(L.freq(98), "98.0")
assert.equal(L.nearest(st, 90).id, "b"); assert.equal(L.nearest([], 90), null); assert.equal(L.nearest(undefined, 90), null)
for (const f of [86, 88.1, 101.3, 109]) assert.equal(L.dialF(L.dialX(f, 86, 109, 382), 86, 109, 382), f, "there and back")
assert.equal(L.dialF(-50, 86, 109, 382), 86); assert.equal(L.dialF(999, 86, 109, 382), 109); assert.equal(L.dialF(5, 86, 109, 0), 86, "no width yet")
assert.equal(L.title(st[0], ["a"]), "A"); assert.notEqual(L.title(st[0], []), "A", "unfound stations keep their secret"); assert.equal(L.title(null, []), "")

// ── between stations ──
assert.equal(L.adrift({ on: true, f: 91.4, station: "b" }, st), 0); assert.equal(L.adrift({ on: false, f: 90, station: "" }, st), 0, "a radio that is off has no static")
assert.equal(L.adrift({ on: true, f: 91.25, station: "b" }, st), 0, "a little off is still clear, as it sounds")
assert.equal(L.adrift({ on: true, f: 90, station: "" }, st), 1); const nobody = L.adrift({ on: true, f: 90, station: "null" }, st); assert.ok(nobody > 0 && nobody < 0.5, "someone sits in the static")
const near = L.adrift({ on: true, f: 90.9, station: "b" }, st); assert.ok(near > 0 && near < 1, "the host comes out of the static as you get closer")
assert.equal(L.adrift({ on: true, f: 90, station: "" }, undefined), 0, "no stations known yet")
const zzz = L.asleep({ on: true, f: 91.4, station: "b", met: ["b"], vol: 0.3, phone: { host: "b" }, recording: true })
assert.deepEqual([zzz.on, zzz.f, zzz.vol, zzz.phone, zzz.recording, plain(zzz.met)], [false, 91.4, 0.3, null, false, ["b"]], "a lost station keeps the dial, not the call")

// ── what it says about itself ──
assert.equal(L.status({ on: true }, "ok", 0.4), "Static")
for (const [k, v] of [["off", "Switched off"], ["busy", "Setting up"], ["setup", "First time"], ["failed", "No answer"]]) assert.equal(L.status({ on: true }, k), v); assert.equal(L.status({ on: true }, "ok"), "On air"); assert.equal(L.status({ on: true }, ""), "Connecting")
assert.equal(L.status({ on: false }, "asleep"), "Off", "a station nobody asked for is off, not lost")
assert.deepEqual([0, 5e5, 6.1e8, 3.44e9].map(b => L.size(b)), ["", "", "610 MB", "3.4 GB"])
assert.equal(L.status({ on: true, starting: true }, "ok"), "Warming up"); assert.equal(L.status({ on: false, error: "x" }, "ok"), "No sound")
assert.deepEqual([3, 1, 2].map(L.linkAfter), ["setup", "failed", "failed"])
assert.equal(L.step("STEP Fetching the voices, 4%"), "Fetching the voices, 4%"); assert.equal(L.step("pip says hello"), "")
assert.equal(Number(/^VERSION = (\d+)/m.exec(read("integrations/radio/systemma_fm/__init__.py"))[1]), L.VERSION, "the shell and its station agree on the version")
assert.ok(L.stale({}) && L.stale({ version: L.VERSION - 1 }) && !L.stale({ version: L.VERSION }) && !L.stale({ version: L.VERSION + 1 }))
let total = 0, tries = 0; for (; L.retryMs(tries) > 0; tries++) { assert.ok(tries < 20, "it stops trying"); total += L.retryMs(tries) }
assert.ok(total > 60000, "long enough for a login where the shell comes up first")

assert.deepEqual(plain(L.files("836000000 1 1 0\n")), { bytes: 836000000, voices: true, ears: true, ai: false }); assert.deepEqual(plain(L.files("")), { bytes: 0, voices: false, ears: false, ai: false })
assert.match(read("services/RadioService.qml"), /^\s*function setUp\(mode\)/m, "setUp is a function, not the end of a comment")
assert.equal(L.remembered('{"f": 94.7, "vol": 0.3, "records": false, "met": ["dub"]}').f, 94.7); assert.equal(L.remembered("{}"), null); assert.equal(L.remembered("half a fi"), null)
{   // a property and a function with one name: the property wins and the function cannot be called
    const src = read("services/RadioService.qml"), props = [...src.matchAll(/^    (?:readonly )?property \w+ (\w+)/gm)].map(m => m[1])
    for (const [, fn] of src.matchAll(/^    function (\w+)\(/gm)) assert.ok(!props.includes(fn), "RadioService." + fn + " is a property as well as a function")
}
assert.match(read("modules/radio/RadioPanel.qml"), /setUp\("setup"\)[\s\S]*setUp\("setup --ai"\)/, "the first time, the AI model is a choice")

// ── portraits ──
assert.deepEqual([0, 0.3, 0.9].map(L.mouth), [0, 1, 2])
assert.equal(L.portrait("dub"), "dub"); assert.equal(L.portrait("someone new"), "null")
for (const id of L.HOSTS) {
    const png = readFileSync(join(root, "modules/radio/hosts", id + ".png"))
    assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [432, 1200], id + ": three pictures of 432 by 400")
}

// ── wiring ──
const station = join(root, "integrations/radio/station.sh")
assert.equal(spawnSync("bash", ["-n", station]).status, 0); assert.ok(statSync(station).mode & 0o100, "station.sh can be run"); assert.equal(spawnSync(station, ["dance"]).status, 2)
{   // a computer without the voices: nothing is fetched before a yes
    const home = mkdtempSync(join(tmpdir(), "radio-")), curl = join(home, "curl"), env = { ...process.env, HOME: home, PATH: home + ":" + process.env.PATH, XDG_RUNTIME_DIR: home }
    for (const k of ["XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_CACHE_HOME"]) delete env[k]
    writeFileSync(curl, "#!/bin/sh\necho used >> " + join(home, "log") + "\nexit 1\n", { mode: 0o755 })
    try {
        if (process.arch === "x64") assert.equal(spawnSync(station, ["start"], { env }).status, 3)
        assert.equal(spawnSync(station, ["size"], { env, encoding: "utf8" }).stdout.trim().split(" ").slice(1).join(" "), "0 0 0", "nothing here")
        const models = join(home, ".local/share/systemma-fm/models"); mkdirSync(join(models, "llama"), { recursive: true }); mkdirSync(join(models, "ears"))
        writeFileSync(join(models, "brain.gguf"), "x"); writeFileSync(join(models, "llama/llama-server"), "x", { mode: 0o755 }); writeFileSync(join(models, "ears/tokens.txt"), "x")
        const parts = () => spawnSync(station, ["size"], { env, encoding: "utf8" }).stdout.trim().split(" ").slice(1).join(" ")
        assert.equal(parts(), "0 1 1"); assert.equal(spawnSync(station, ["drop", "ai"], { env }).status, 0); assert.equal(parts(), "0 1 0", "only the AI goes")
        assert.equal(spawnSync(station, ["drop", "ears"], { env }).status, 0); assert.equal(parts(), "0 0 0"); assert.equal(spawnSync(station, ["drop", "voices"], { env }).status, 2)
        rmSync(join(home, ".local"), { recursive: true })
        assert.ok(!existsSync(join(home, "log")) && !existsSync(join(home, ".local/bin")), "nothing fetched, nothing put in place")
    } finally { rmSync(home, { recursive: true, force: true }) }
}
const H = createContext({}); runInContext(read("services/state/StateHelpers.js").replace(/^\.(pragma|import).*$/gm, ""), H)
const lay = { bars: { top: { left: [], center: ["clock"], right: ["net"] } }, radio: {}, games: {} }
assert.ok(H.putGamesOnBar(lay) && H.putOnBar(lay, "radio") && !H.putOnBar(lay, "radio"))
const pen = { barStyle: "relay", bars: { top: { enabled: false, left: [], center: ["clock"], right: [] } }, radio: {}, games: {} }; H.carryGames(pen, lay)
assert.ok(pen.radio.away && pen.games.away && !H.onBar(pen, "radio"), "a look with no place for them remembers both")
const back = { bars: { top: { left: [], center: ["clock"], right: [] } }, radio: { away: true }, games: { away: true } }; H.carryGames(back, pen)
assert.deepEqual(plain(back.bars.top.center), ["clock", "games", "radio"]); assert.ok(H.takeOffBar(back, "radio") && H.gamesOnBar(back) && !H.onBar(back, "radio"))
const V = createContext({}); runInContext(validatorSource().replace(/^\.(pragma|import).*$/gm, ""), V)
assert.equal(V.checkValue("layout", "radio.enabled", false), ""); assert.notEqual(V.checkValue("layout", "radio.enabled", 0), "")
const service = read("services/RadioService.qml"), panel = readdirSync(join(root, "modules/radio")).filter(f => f.endsWith(".qml")).map(f => read("modules/radio/" + f)).join("\n")
assert.doesNotMatch(service, /repeat:\s*true|WebEngine|XMLHttpRequest/, "one socket, no polling, no browser")
assert.match(read("modules/EssentialsHost.qml"), /LazyLoader \{ active: Ui\.radioOpen && RadioService\.enabled; source: Qt\.resolvedUrl\("radio\/RadioPanel\.qml"\)/)
assert.match(read("services/Ui.qml"), /exclusiveOverlays:[^\]]*"radioOpen"/s)
assert.match(read("services/hypr/HyprGlassConfig.js"), /\|radio\|/, "the panel blurs like the others")
assert.doesNotMatch(service, /\|\| linger\.running/, "restarting the timer must not drop the line")
assert.match(read("modules/radio/RadioPhone.qml"), /Component\.onDestruction:[^\n]*hold\(false\)/, "a closed panel never leaves the microphone open")
assert.match(read("modules/radio/RadioStage.qml"), /plain: InkLevel\.plain \|\| GraphicsInfo\.api === GraphicsInfo\.Software/, "the ink setting and less motion get the still portrait")
assert.match(read("modules/radio/RadioHost.qml"), /running: host\.visible && \(host\.drift > 0/, "a clear station costs nothing")
const onAir = [...read("integrations/radio/systemma_fm/web/stations.js").matchAll(/\{id:'(\w+)',f:/g)].map(m => m[1])
assert.deepEqual([...onAir, "null"].sort(), [...L.HOSTS].sort(), "every station has its creature")
const icons = new Set([...read("components/LineIcon.qml").matchAll(/^\s+(\w+): "M/gm)].map(m => m[1]))
for (const [, n] of (panel + read("modules/bar/RadioModule.qml")).matchAll(/(?:iconName|LineIcon \{ name): "(\w+)"/g)) assert.ok(icons.has(n), "icon " + n)
assert.ok(existsSync(join(root, "modules/bar/RadioModule.qml")))
console.log("radio-check passed")
