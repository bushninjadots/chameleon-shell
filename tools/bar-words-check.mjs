#!/usr/bin/env node
// bar-words-check — the bar's own words follow the look (geometry barWords: plain | capitals), your titles and names never do,
// and every panel closes with the same button. Run: node tools/bar-words-check.mjs
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), read = f => readFileSync(join(root, f), "utf8")
const word = new Function("capitals", read("modules/bar/Module.qml").match(/function word\(plain, caps\) \{[^\n]*\}/)[0] + "; return word")
assert.equal(word(false)("No media"), "No media"); assert.equal(word(true)("No media"), "NO MEDIA")
assert.equal(word(false)("Muted", "MUTE"), "Muted"); assert.equal(word(true)("Muted", "MUTE"), "MUTE")
assert.match(read("services/state/GeometryState.qml"), /barWords: "plain"/); assert.match(read("services/state/StateValidator.js"), /barWords: \["plain", "capitals"\]/)
for (const f of readdirSync(join(root, "presets")).filter(f => f.endsWith(".json"))) {
    const g = JSON.parse(read("presets/" + f)).geometry
    if (g && g.global) assert.equal(g.global.barWords, f === "neon-noir.json" ? "capitals" : undefined, f)
}
for (const f of readdirSync(join(root, "modules/bar")).filter(f => f.endsWith("Module.qml"))) {
    const s = read("modules/bar/" + f)
    for (const m of s.matchAll(/\bword\(((?:[^()]|\([^()]*\))*)\)/g)) assert.ok(!/MprisService|ssid|rawTitle|LyricsService/.test(m[1]), f + ": a name goes through word(): " + m[0])
    for (const m of s.matchAll(/text: "([^"\\]*)"/g)) assert.ok(!/[A-Z]{4}/.test(m[1]), f + ": capitals written out: " + m[1])
}
for (const f of ["modules/SetupsSheet.qml", "modules/notif/NotifHistory.qml", "modules/bento/BentoHeader.qml", "modules/herdr/HerdrHeader.qml", "modules/apart/ApartHeader.qml", "modules/customizer/SettingsPanel.qml",
    "modules/customizer/SettingsCompactHeader.qml", "modules/wallpaper/views/WallHeaderBar.qml", "components/PanelHeader.qml",
    ...["ColorPickerPopup", "DisplayPopup", "DrivesPopup", "TaskManagerDrawer", "PolkitDialog"].map(n => "modules/essentials/" + n + ".qml")]) assert.match(read(f), /\bCloseButton \{/, f)
console.log("bar-words-check: OK")
