#!/usr/bin/env node
// untrusted-text-check — a Qt Quick Text {} left on the default AutoText renders "<img src=http://…>" as a remote image
// fetch. Every Text whose text binds to outside strings (song titles, lyrics, notifications, Wi-Fi/Bluetooth names, app
// names) must say textFormat explicitly (Text.PlainText). Found in the 2026-12-20 island audit: an SSID made the shell
// fetch a URL when the network island opened. Also checks that ConnLabel no longer re-enables AutoText.
import { readFileSync, readdirSync, statSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const UNTRUSTED = /(MprisService\.(title|artist|album)|\.track(Title|Artist|Album)|LyricsService\.|lyric|transient(Title|Body|App)|\bsummary\b|\.body\b|appName|\bssid\b|\.identity\b|notif)/i
function walk(dir, out = []) {
    for (const n of readdirSync(dir)) {
        const p = join(dir, n)
        if (statSync(p).isDirectory()) walk(p, out); else if (n.endsWith(".qml")) out.push(p)
    }
    return out
}
const bad = []
for (const f of ["modules", "components", "lock"].flatMap(d => walk(join(root, d)))) {
    const s = readFileSync(f, "utf8"), re = /\bText\s*\{/g
    let m
    while ((m = re.exec(s))) {
        if (/[A-Za-z0-9_.]$/.test(s.slice(Math.max(0, m.index - 1), m.index))) continue
        let i = m.index + m[0].length, d = 1
        while (i < s.length && d > 0) { if (s[i] === "{") d++; else if (s[i] === "}") d--; i++ }
        let own = "", dd = 0
        for (const ch of s.slice(m.index + m[0].length, i - 1)) { if (ch === "{") dd++; if (dd === 0) own += ch; if (ch === "}") dd-- }
        const tm = own.match(/(?:^|[;\n])\s*text:\s*([^;\n]*)/)
        if (tm && !/textFormat/.test(own) && UNTRUSTED.test(tm[1])) bad.push(f.slice(root.length) + ":" + s.slice(0, m.index).split("\n").length)
    }
}
const conn = readFileSync(join(root, "modules/connections/ConnLabel.qml"), "utf8")
if (/textFormat:\s*Text\.(AutoText|StyledText|RichText)/.test(conn)) bad.push("modules/connections/ConnLabel.qml: re-enables markup for SSIDs/device names")
const ns = readFileSync(join(root, "services/NotificationService.qml"), "utf8")
if (!/body: root\._plain\(n\.body\)/.test(ns)) bad.push("services/NotificationService.qml: notification body no longer stripped of tags")
if (bad.length) { console.error("untrusted-text-check: " + bad.length + " Text element(s) render outside text as markup:\n  " + bad.join("\n  ")); process.exit(1) }
console.log("untrusted-text-check: all outside text renders as plain text")
