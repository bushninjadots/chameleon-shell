#!/usr/bin/env node
// radio-check — what the radio panel reads from Systemma FM (services/radio/RadioLogic.js) and how it is wired up:
// socket lines, the dial's arithmetic, the portraits' dots, and that no colour, poll or browser slips in.
import assert from "node:assert/strict"
import { existsSync, readFileSync, readdirSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { createContext, runInContext } from "node:vm"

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
assert.equal(L.status({ on: true }, "missing"), "Needs Python"); assert.equal(L.status({ on: true }, "ok"), "On air"); assert.equal(L.status({ on: true }, ""), "Connecting")
assert.equal(L.status({ on: true, starting: true }, "ok"), "Warming up"); assert.equal(L.status({ on: false, error: "x" }, "ok"), "No sound")
assert.deepEqual([0, 3, 1].map(L.linkAfterStart), ["ok", "missing", "failed"])
let total = 0, tries = 0; for (; L.retryMs(tries) > 0; tries++) { assert.ok(tries < 20, "it stops trying"); total += L.retryMs(tries) }
assert.ok(total > 60000, "long enough for a login where the shell comes up first")

// ── portraits ──
assert.deepEqual([0, 0.3, 0.9].map(L.mouth), [0, 1, 2])
assert.equal(L.portrait("dub"), "dub"); assert.equal(L.portrait("someone new"), "null")
for (const id of L.HOSTS) {
    const png = readFileSync(join(root, "modules/radio/hosts", id + ".png"))
    assert.deepEqual([png.readUInt32BE(16), png.readUInt32BE(20)], [432, 1200], id + ": three pictures of 432 by 400")
}

// ── wiring ──
const service = read("services/RadioService.qml"), panel = readdirSync(join(root, "modules/radio")).filter(f => f.endsWith(".qml")).map(f => read("modules/radio/" + f)).join("\n")
assert.doesNotMatch(service, /repeat:\s*true|WebEngine|XMLHttpRequest/, "one socket, no polling, no browser")
assert.match(read("modules/EssentialsHost.qml"), /LazyLoader \{ active: Ui\.radioOpen; source: Qt\.resolvedUrl\("radio\/RadioPanel\.qml"\)/)
assert.match(read("services/Ui.qml"), /exclusiveOverlays:[^\]]*"radioOpen"/s)
assert.match(read("services/hypr/HyprGlassConfig.js"), /\|radio\|/, "the panel blurs like the others")
assert.doesNotMatch(service, /\|\| linger\.running/, "restarting the timer must not drop the line")
assert.match(read("modules/radio/RadioPhone.qml"), /Component\.onDestruction:[^\n]*hold\(false\)/, "a closed panel never leaves the microphone open")
assert.match(read("modules/radio/RadioStage.qml"), /plain: InkLevel\.plain \|\| GraphicsInfo\.api === GraphicsInfo\.Software/, "the ink setting and less motion get the still portrait")
assert.match(read("modules/radio/RadioHost.qml"), /running: host\.visible && \(host\.drift > 0/, "a clear station costs nothing")
// ── the station ships with the shell ──
assert.doesNotMatch(service, /\.local\/bin/, "no copy installed apart"); assert.match(service, /shellDir \+ "\/tools\/radio\.sh", "start"/)
for (const f of ["__main__.py", "server.py", "remote.py", "web/stations.js", "web/music.js", "player/player.mjs", "player/node_modules/node-web-audio-api/node-web-audio-api.linux-x64-gnu.node"]) assert.ok(existsSync(join(root, "tools/systemma-fm/systemma_fm", f)), f)
const onAir = [...read("tools/systemma-fm/systemma_fm/web/stations.js").matchAll(/\{id:'(\w+)',f:/g)].map(m => m[1])
assert.deepEqual([...onAir, "null"].sort(), [...L.HOSTS].sort(), "every station has its creature")
assert.ok(readdirSync(join(root, "tools/systemma-fm/systemma_fm/spoken")).filter(f => f.endsWith(".mp3")).length > 50, "the adverts and jingles come spoken")

const icons = new Set([...read("components/LineIcon.qml").matchAll(/^\s+(\w+): "M/gm)].map(m => m[1]))
for (const [, n] of (panel + read("modules/bar/RadioModule.qml")).matchAll(/(?:iconName|LineIcon \{ name): "(\w+)"/g)) assert.ok(icons.has(n), "icon " + n)
assert.ok(existsSync(join(root, "modules/bar/RadioModule.qml")))
console.log("radio-check passed")
