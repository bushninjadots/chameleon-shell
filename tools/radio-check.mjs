#!/usr/bin/env node
// radio-check — what the radio panel reads from Systemma FM (services/radio/RadioLogic.js) and how it is wired up:
// socket lines, the dial's arithmetic, the portraits' dots, and that no colour, poll or browser slips in.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { createContext, runInContext } from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url)), read = p => readFileSync(join(root, p), "utf8")
const L = createContext({ qsTr: s => s })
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

// ── what it says about itself ──
for (const [k, v] of [["off", "Switched off"], ["busy", "Setting up"], ["setup", "First time"], ["failed", "No answer"]]) assert.equal(L.status({ on: true }, k), v); assert.equal(L.status({ on: true }, "ok"), "On air"); assert.equal(L.status({ on: true }, ""), "Connecting")
assert.equal(L.status({ on: true, starting: true }, "ok"), "Warming up"); assert.equal(L.status({ on: false, error: "x" }, "ok"), "No sound")
assert.deepEqual([3, 1, 2].map(L.linkAfter), ["setup", "failed", "failed"])
assert.equal(L.step("STEP Fetching the voices, 4%"), "Fetching the voices, 4%"); assert.equal(L.step("pip says hello"), "")
assert.equal(Number(/^VERSION = (\d+)/m.exec(read("integrations/radio/systemma_fm/__init__.py"))[1]), L.VERSION, "the shell and its station agree on the version")
assert.ok(L.stale({}) && L.stale({ version: L.VERSION - 1 }) && !L.stale({ version: L.VERSION }) && !L.stale({ version: L.VERSION + 1 }))
let total = 0, tries = 0; for (; L.retryMs(tries) > 0; tries++) { assert.ok(tries < 20, "it stops trying"); total += L.retryMs(tries) }
assert.ok(total > 60000, "long enough for a login where the shell comes up first")

// ── portraits ──
assert.deepEqual([0, 0.3, 0.9].map(L.mouth), [0, 1, 2])
assert.equal(L.dots("", "0f0n", 2).length, 4, "a new print draws every dot")
assert.equal(L.dots("0f0n", "0f0n", 2).length, 0, "the same print draws none")
const blank = "0".repeat(100), one = blank.slice(0, 55) + "f" + blank.slice(56)
assert.equal(L.dots(blank, one, 10).length, 9, "a change redraws itself and the ring around it")
assert.equal(L.dots(blank, "f" + blank.slice(1), 10).length, 4, "and stays inside at a corner")
assert.deepEqual(plain(L.dots("", "f", 1)), [{ x: 0, y: 0, r: 1, second: false }]); assert.equal(L.dots("", "n", 1)[0].second, true)

// ── wiring ──
const station = join(root, "integrations/radio/station.sh")
assert.equal(spawnSync("bash", ["-n", station]).status, 0); assert.ok(statSync(station).mode & 0o100, "station.sh can be run"); assert.equal(spawnSync(station, ["dance"]).status, 2)
{   // a computer without the voices: nothing is fetched before a yes
    const home = mkdtempSync(join(tmpdir(), "radio-")), curl = join(home, "curl"), env = { ...process.env, HOME: home, PATH: home + ":" + process.env.PATH, XDG_RUNTIME_DIR: home }
    for (const k of ["XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_CACHE_HOME"]) delete env[k]
    writeFileSync(curl, "#!/bin/sh\necho used >> " + join(home, "log") + "\nexit 1\n", { mode: 0o755 })
    try {
        if (process.arch === "x64") assert.equal(spawnSync(station, ["start"], { env }).status, 3)
        assert.ok(!existsSync(join(home, "log")) && !existsSync(join(home, ".local/bin")), "nothing fetched, nothing put in place")
    } finally { rmSync(home, { recursive: true, force: true }) }
}
const H = createContext({}); runInContext(read("services/state/StateHelpers.js").replace(/^\.(pragma|import).*$/gm, ""), H)
const lay = { bars: { top: { left: [], center: ["clock"], right: ["net"] } }, radio: {}, games: {} }
assert.ok(H.putGamesOnBar(lay) && H.putOnBar(lay, "radio") && !H.putOnBar(lay, "radio"))
const pen = { barStyle: "faultline", bars: { top: { enabled: false, left: [], center: ["clock"], right: [] } }, radio: {}, games: {} }; H.carryGames(pen, lay)
assert.ok(H.onPen(pen, "radio") && H.onPen(pen, "games"), "Faultline draws both itself")
const back = { bars: { top: { left: [], center: ["clock"], right: [] } }, radio: { away: true }, games: { away: true } }; H.carryGames(back, pen)
assert.deepEqual(plain(back.bars.top.center), ["clock", "games", "radio"]); assert.ok(H.takeOffBar(back, "radio") && H.gamesOnBar(back) && !H.onBar(back, "radio"))
const V = createContext({}); runInContext(validatorSource().replace(/^\.(pragma|import).*$/gm, ""), V)
assert.equal(V.checkValue("layout", "radio.enabled", false), ""); assert.notEqual(V.checkValue("layout", "radio.enabled", 0), "")
const service = read("services/RadioService.qml"), panel = readdirSync(join(root, "modules/radio")).map(f => read("modules/radio/" + f)).join("\n")
assert.doesNotMatch(service, /repeat:\s*true|WebEngine|XMLHttpRequest/, "one socket, no polling, no browser")
assert.match(read("modules/EssentialsHost.qml"), /LazyLoader \{ active: Ui\.radioOpen && RadioService\.enabled; source: Qt\.resolvedUrl\("radio\/RadioPanel\.qml"\)/)
assert.match(read("services/Ui.qml"), /exclusiveOverlays:[^\]]*"radioOpen"/s)
assert.match(read("services/hypr/HyprGlassConfig.js"), /\|radio\|/, "the panel blurs like the others")
const icons = new Set([...read("components/LineIcon.qml").matchAll(/^\s+(\w+): "M/gm)].map(m => m[1]))
for (const [, n] of (panel + read("modules/bar/RadioModule.qml")).matchAll(/(?:iconName|LineIcon \{ name): "(\w+)"/g)) assert.ok(icons.has(n), "icon " + n)
assert.ok(existsSync(join(root, "modules/bar/RadioModule.qml")))
console.log("radio-check passed")
