#!/usr/bin/env node
// zen-stats-check — cases for the Zen start page: the dates and names behind its statistics (integrations/zen/startpage-history.mjs),
// the escaping of page titles (startpage-core.js), and that every panel, switch and file has its other half.
// Run: node tools/zen-stats-check.mjs   (exit 1 on any failure)
import { existsSync, readFileSync } from "node:fs"
import vm from "node:vm"
import { AT_VISITS, dayKey, daysBack, domainOf, spanOf } from "../integrations/zen/startpage-history.mjs"

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const at = (...parts) => new Date(...parts).getTime()
const read = name => readFileSync(new URL("../" + name, import.meta.url), "utf8")

const now = at(2026, 11, 31, 14, 30, 5)
check("daysBack: midnight today", daysBack(0, now) === at(2026, 11, 31), daysBack(0, now))
check("daysBack: over a month", daysBack(31, now) === at(2026, 10, 30), daysBack(31, now))
check("daysBack: over a clock change it is still midnight", new Date(daysBack(300, now)).getHours() === 0, daysBack(300, now))
check("dayKey: two digits", dayKey(at(2027, 0, 2, 23, 59)) === "2027-01-02", dayKey(at(2027, 0, 2, 23, 59)))

const today = spanOf("Today", now), week = spanOf("Week", now), month = spanOf("Month", now)
check("today is compared with yesterday until the same time", today.from === at(2026, 11, 31) && today.beforeFrom === at(2026, 11, 30) && today.beforeTo === at(2026, 11, 30, 14, 30, 5), today)
check("a week is seven days with today, compared with the seven before", week.from === at(2026, 11, 25) && week.beforeFrom === at(2026, 11, 18) && week.beforeTo === at(2026, 11, 24, 14, 30, 5), week)
check("a month is thirty days", month.from === at(2026, 11, 2) && month.beforeFrom === at(2026, 10, 2), month)
check("a period and the one before it never overlap", [today, week, month].every(s => s.beforeTo < s.from && s.beforeFrom < s.beforeTo && s.from < s.to), null)

const base = name => { if (!/[a-z]\.[a-z]+$/.test(name)) throw new Error("no public domain"); return name.split(".").slice(-2).join(".") }
check("domainOf: one site for all its hosts", domainOf("music.youtube.com", base) === "youtube.com" && domainOf(".www.youtube.com", base) === "youtube.com", null)
check("domainOf: a machine at home keeps its name", domainOf("192.168.1.2", base) === "192.168.1.2" && domainOf("localhost", base) === "localhost" && domainOf("", base) === "", null)
check("visits leave out frames and downloads", /hidden = 0/.test(AT_VISITS) && /NOT IN \(4, 7, 8\)/.test(AT_VISITS), AT_VISITS)

// the page draws with innerHTML, so nothing a website calls itself may become markup
const window = { addEventListener() {} }, document = { addEventListener() {} }
const SP = vm.runInNewContext(read("integrations/zen/startpage-core.js") + "\n;SP", { window, document, addEventListener() {}, URL, Intl, Date, JSON, console, CSS: { escape: s => s } })
const bad = `<img src=x onerror="alert('1')">&`
check("h escapes a title", String(SP.h`<b title="${bad}">${bad}</b>`).match(/[<>]/g).length === 4 && !String(SP.h`<b>${[bad, [bad]]}</b>`).includes("<img"), String(SP.h`<b>${bad}</b>`))
check("h keeps its own markup, once", String(SP.h`<p>${SP.h`<b>${"a&b"}</b>`}</p>`) === "<p><b>a&#38;b</b></p>", String(SP.h`<p>${SP.h`<b>${"a&b"}</b>`}</p>`))
check("h leaves out what is not there but writes 0", String(SP.h`${false}${null}${undefined}${0}`) === "0", String(SP.h`${false}${null}${undefined}${0}`))
check("siteName", SP.siteName("(5) Harbour - YouTube", "youtube.com") === "YouTube" && SP.siteName("", "figma.com") === "Figma", SP.siteName("", "figma.com"))
check("size", SP.size(5 * 1048576) === "5 MB" && SP.size(1.5 * 1073741824).startsWith("1") && SP.size(0) === "0 MB", SP.size(0))
check("span", SP.span(0) === "0 min" && SP.span(59.6) === "1 h 00" && SP.span(125) === "2 h 05", SP.span(59.6))

// both halves
const page = ["core", "search", "panels", "stats", "widgets"].map(n => read(`integrations/zen/startpage-${n}.js`)).join("") + read("integrations/zen/startpage.js")
const bridge = read("integrations/zen/startpage-bridge.sys.mjs"), shell = read("modules/essentials/ZenDeskState.qml"), html = read("integrations/zen/startpage.html")
const made = [...page.matchAll(/\bpanel\("([a-z]+)"/g)].map(m => m[1])
const placed = [...page.match(/const defaults = \{[\s\S]*?\n {2}\};/)[0].matchAll(/"([a-z]+)"/g)].map(m => m[1])
check("every panel has a place and every place a panel", made.length > 10 && made.slice().sort().join() === placed.slice().sort().join(), { made, placed })
const files = [...html.matchAll(/(?:src|href)="([^"]+)"/g)].map(m => m[1])
check("every file of the page is installed", files.every(f => bridge.includes(`"${f}"`)), files.filter(f => !bridge.includes(`"${f}"`)))
check("every installed file exists", [...bridge.matchAll(/\["(startpage[^"]*)", /g)].every(m => existsSync(new URL("../integrations/zen/" + m[1], import.meta.url))), null)
const asked = ["wifi", "bt", "dnd", "night", "awake", "mic", "volume", "brightness", ...[...page.matchAll(/SP\.act\("([a-z]+)"/g)].map(m => m[1]), "toggle", "next", "previous"]
check("the shell knows every switch of the page", asked.every(name => shell.includes(`case "${name}":`)), asked.filter(name => !shell.includes(`case "${name}":`)))
check("no style attribute, the page's policy refuses it", !/<[a-z][^>]*\sstyle=/.test(page + html), null)

console.log(fails ? `${fails} failed` : "all ok")
process.exit(fails ? 1 : 0)
