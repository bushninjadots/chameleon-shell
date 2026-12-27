#!/usr/bin/env node
// app-suit-check — the widgets that suit an app and what is chosen for one app (services/frame/AppSuit.js), and which window
// decides when several are open (WindowFill.keeper).
import { readFileSync } from "node:fs"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), src = p => readFileSync(root + p, "utf8")
function lib(path, box = {}) {
    const code = src(path).replace(/^\.pragma library/m, "").replace(/^\.import .*$/gm, ""), names = [...code.matchAll(/^(?:function|var) (\w+)/gm)].map(m => m[1])
    vm.runInNewContext(code + "\n;__out = { " + names.join(", ") + " }", box)
    return box.__out
}
let failed = 0, n = 0
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b)
const ok = (name, cond, got) => { n++; if (!cond) { failed++; console.log("FAIL " + name + (got === undefined ? "" : " " + JSON.stringify(got))) } }
const S = lib("services/frame/AppSuit.js", { WM: { addWidget: (l, type, screen, id, seed) => l.concat([{ id, type, ...seed }]) } })
const F = lib("services/frame/WindowFill.js")

// ── what an app is ──
ok("known by its class", S.kind("Spotify", null) === "music" && S.kind("kitty", null) === "work" && S.kind("com.mitchellh.ghostty", null) === "work")
ok("known by what it says it is", S.kind("x", { categories: ["AudioVideo", "Music"] }) === "music" && S.kind("x", { categories: ["System", "TerminalEmulator"] }) === "work")
ok("a film player is not a music player", S.kind("mpv", { categories: ["AudioVideo", "Audio", "Video", "Player"] }) === "")
ok("anything else is nothing", S.kind("firefox", { categories: ["Network"] }) === "" && S.kind("", null) === "" && S.kind(undefined, undefined) === "")
ok("no class is in both lists", S.MUSIC.every(c => !S.WORK.includes(c)) && S.MUSIC.concat(S.WORK).every(c => c === S.key(c)))

// ── the choices ──
const saved = S.clean({ "Org.App": { room: "none", set: "own" }, bad: { room: "x", set: 3 }, list: [], none: null })
ok("rubbish is dropped", same(saved, { "org.app": { room: "none", set: "own" } }), saved)
ok("not a map at all", ["x", [1], null, undefined, 4].every(v => same(S.clean(v), {})))
ok("a class with dots, in any case", S.choice("org.APP", saved).room === "none" && S.choice("other", saved).room === "auto")
ok("a class named like a built-in", S.choice("constructor", saved).room === "auto" && S.choice("toString", saved).set === "auto")
const one = S.chosen("kitty", saved, "room", "beside")
ok("one part changes, the rest stays", same(one, { "org.app": { room: "none", set: "own" }, kitty: { room: "beside", set: "auto" } }) && !saved.kitty, one)
ok("back to normal is forgotten", same(S.chosen("kitty", one, "room", "auto"), saved))

// ── which set ──
const there = { music: true }, set = (cls, apps, on = true, t = there) => S.setFor(cls, null, apps, on, t)
ok("what suits it", set("spotify", {}) === "music" && set("kitty", {}) === "work" && set("firefox", {}) === "")
ok("switched off for all", set("spotify", {}, false) === "")
ok("chosen by hand even when switched off", set("firefox", { firefox: { room: "auto", set: "music" } }, false) === "music")
ok("your own", set("spotify", { spotify: { room: "auto", set: "own" } }) === "")
ok("no music without a player", set("spotify", {}, true, { music: false }) === "")

// ── the widgets ──
const o = [16, 40, 1904, 1064], mine = (id, type, more = {}) => ({ id, type, x: 1610, y: 70, w: 272, h: 176, edge: "right", place: "frame", tone: "accent", ...more })
const own = [mine("c", "clock"), mine("t", "telemetry"), mine("k", "calendar")], types = l => l.map(w => w.type).join()
ok("no set, no change", S.widgets("", own, "right", o, {}) === own)
const music = S.widgets("music", own, "right", o, {})
ok("music: cover, lyrics and the clock", types(music) === "media,lyrics,clock", types(music))
ok("agents at work: them, the load and the clock", types(S.widgets("work", own, "right", o, { agents: true })) === "herdr,telemetry,clock")
ok("no agent: everything stays", same(S.widgets("work", own, "right", o, { agents: false }).map(w => w.id).sort(), ["c", "k", "t"]))
ok("one you have is used, not doubled", S.widgets("work", own, "right", o, { agents: true }).find(w => w.type === "telemetry").id === "t")
ok("a new one looks like yours and is as wide", music[0].tone === "accent" && music[0].w === 272 && music[0].place === "frame")
for (const edge of ["left", "right", "top", "bottom"]) for (const s of ["music", "work"])
    for (const w of S.widgets(s, [mine("c", "clock")], edge, o, { agents: true }).filter(w => w.id.startsWith("suit-")))
        ok(`${s} ${edge}: ${w.type} is on its edge and inside the frame`, w.edge === edge && w.x >= o[0] && w.x + w.w <= o[2] && w.y >= o[1] && w.y + w.h <= o[3], w)
ok("your widgets are never changed", same(own, [mine("c", "clock"), mine("t", "telemetry"), mine("k", "calendar")]))
ok("the edge most of them live on", S.homeEdge({ a: { edge: "left" }, b: { edge: "left" }, c: { edge: "right" } }) === "left" && S.homeEdge({}) === "right")

// ── several windows ──
const win = (cls, more = {}) => ({ class: cls, floating: false, fullscreen: 0, ...more }), always = c => c.class === "kitty"
ok("one that always leaves a strip", F.keeper([win("firefox"), win("kitty")], always)?.class === "kitty")
ok("nobody asked for it", F.keeper([win("firefox")], always) === null && F.keeper([], always) === null)
ok("a floating one does not decide", F.keeper([win("kitty", { floating: true })], always) === null)
ok("not beside full screen", F.keeper([win("kitty"), win("film", { fullscreen: 2 })], always) === null)

console.log(failed ? `${failed} of ${n} failed` : `app-suit-check: ${n} checks passed`)
process.exit(failed ? 1 : 0)
