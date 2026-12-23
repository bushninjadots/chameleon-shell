#!/usr/bin/env node
// bento-check — cases for modules/bento/BentoLogic.js (view routing, fault line, key map).
// Run: node tools/bento-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const src = readFileSync(root + "modules/bento/BentoLogic.js", "utf8")
const L = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(L, { normalizeView, toggleView, faultLine, keyAction, audioFault, wifiMeta })", { L, Math, Object, String })

let fails = 0
const eq = (got, want, name) => {
    const ok = JSON.stringify(got) === JSON.stringify(want)
    if (!ok) { fails++; console.log("FAIL " + (name || "") + "  got: " + JSON.stringify(got) + "  want: " + JSON.stringify(want)) }
}
const s = (o) => Object.assign({ connected: true, lastError: "", cpuTemp: 50, battPct: 0.8, charging: false }, o)

eq(L.normalizeView(""), "", "normalize empty"); eq(L.normalizeView(null), "", "normalize null")
eq(L.normalizeView("wifi"), "wifi", "normalize wifi"); eq(L.normalizeView("nope"), "home", "normalize unknown")
eq(L.normalizeView("agenda"), "agenda", "normalize calendar agenda"); eq(L.normalizeView("power"), "power", "normalize power")
eq(L.normalizeView("media"), "media", "normalize dedicated media view")
eq(L.toggleView("", undefined), "home", "toggle open"); eq(L.toggleView("home", "home"), "", "toggle close")
eq(L.toggleView("home", "audio"), "audio", "toggle switch"); eq(L.toggleView("wifi", "nope"), "home", "toggle unknown")
eq(L.faultLine(s({})), "", "no fault")
eq(L.faultLine(s({ connected: false, battPct: -1 })), "[!] NET // OFFLINE — no active link", "offline")
eq(L.faultLine(s({ lastError: "auth failed", battPct: -1 })), "[!] auth failed", "net error")
eq(L.faultLine(s({ cpuTemp: 91, battPct: 0.1 })), "[!] THERMAL // 91°C — throttling likely", "thermal first")
eq(L.faultLine(s({ battPct: 0.1 })), "[!] BAT // 10% — plug in", "battery low")
eq(L.faultLine(s({ battPct: 0.1, charging: true })), "", "battery charging")
eq(L.faultLine(s({ battPct: -1 })), "", "no battery")
eq(L.keyAction("1"), "toggle-net"); eq(L.keyAction("2"), "toggle-bt"); eq(L.keyAction("3"), "toggle-dnd")
eq(L.keyAction("4"), "toggle-glass"); eq(L.keyAction("w"), "view-wifi"); eq(L.keyAction("b"), "view-bt")
eq(L.keyAction("A"), "view-audio"); eq(L.keyAction(" "), "play-pause"); eq(L.keyAction("x"), ""); eq(L.keyAction(""), "")

eq(L.audioFault(true), "", "audio sink ok")
eq(L.audioFault(false), "[!] AUDIO // NO PIPEWIRE OUTPUT SINK", "audio no sink")
eq(L.wifiMeta(true, 3), "3 FOUND", "wifi meta on"); eq(L.wifiMeta(false, 3), "OFF", "wifi meta off")

const monolith = readFileSync(root + "modules/bento/BentoMonolith.qml", "utf8")
const rightField = monolith.slice(monolith.indexOf("id: rightField"), monolith.indexOf("id: lensBar"))
const scrimAlpha = Number((rightField.match(/Qt\.rgba\(Theme\.base\.r, Theme\.base\.g, Theme\.base\.b, (0\.\d+)\)/) || [])[1])
if (!(scrimAlpha >= 0.82)) { fails++; console.log("FAIL Bento right control field scrim alpha: " + scrimAlpha) }
const slab = readFileSync(root + "modules/bento/BentoSlab.qml", "utf8")
if (!/scrimAll:\s*!root\.monolithActive/.test(slab)) { fails++; console.log("FAIL Bento grid view does not scrim the ink backdrop") }
if (!readFileSync(root + "modules/bento/BentoInkBackdrop.qml", "utf8").includes("property bool scrimAll")) { fails++; console.log("FAIL BentoInkBackdrop lacks scrimAll") }
const pill = readFileSync(root + "modules/bento/BentoPillChip.qml", "utf8")
if (!/anchors\.fill: parent\s*\n\s*anchors\.margins: -1/.test(pill) || !pill.includes("implicitHeight: root.compact ? 22 : 26")) {
    fails++; console.log("FAIL BentoPillChip compact hit area must reach 24x24 without changing the 22 px visual")
}

// built once, ahead of the first open, and kept: rebuilding on every open froze the bar for a sixth of a second or more
const bentoHost = readFileSync(root + "modules/bar/BarBentoHost.qml", "utf8")
if (!/Timer\s*\{[^}]*host\.wanted[^}]*host\.build\(false\)/.test(bentoHost)) { fails++; console.log("FAIL BarBentoHost must build Bento ahead of the first open") }
if ((bentoHost.match(/bentoLoader\.source = ""/g) || []).length !== 1 || !/fresh && hadKeys\) bentoLoader\.source = ""/.test(bentoHost)) {
    fails++; console.log("FAIL BarBentoHost may drop the built panel only for a fresh keyboard open")
}

console.log(fails ? fails + " failing" : "all cases pass")
process.exit(fails ? 1 : 0)
