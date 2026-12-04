#!/usr/bin/env node
// deck-check — cases for services/deck/DeckRank.js (Command Deck ranking, placeholders, usage).
// Run: node tools/deck-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = readFileSync(fileURLToPath(new URL("../services/deck/DeckRank.js", import.meta.url)), "utf8")
const R = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(R, { rank, anchors, fill, invocation, runMode, bump, togglePin, frecency, score, tokensOf })", { R, Math, Object, String })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }

const items = [
    { id: "k.term", tab: "KEYS", group: "KEYS // APPS", name: "SUPER + RETURN", blurb: "Terminal", keys: ["SUPER + RETURN"] },
    { id: "k.shot", tab: "KEYS", group: "KEYS // TOOLS", name: "SUPER + S", blurb: "Screenshot region", keys: ["SUPER + S"] },
    { id: "git.log", tab: "COMMANDS", group: "GIT & GH", name: "git log --graph", blurb: "graph", run: "git log --graph -n <count>" },
    { id: "git.st", tab: "COMMANDS", group: "GIT & GH", name: "git status -sb", blurb: "short status", run: "git status -sb" },
    { id: "sys.btop", tab: "TOOLS", group: "SYSTEM", name: "btop", blurb: "Live CPU", run: "btop" },
    { id: "arch.yay", tab: "COMMANDS", group: "ARCH // UPD", name: "yay -Syu", blurb: "Upgrade", run: "yay -Syu" },
]
const now = 1_800_000_000

let rows = R.rank(items, "", "COMMANDS", {}, now)
check("empty query keeps the tab, groups in scan order", rows.map(r => r.item.id).join() === "git.log,git.st,arch.yay", rows.map(r => r.item.id))
check("anchors mark each group start", JSON.stringify(R.anchors(rows).map(a => a.index)) === "[0,2]", R.anchors(rows))

rows = R.rank(items, "", "COMMANDS", { pins: ["arch.yay"], use: { "git.st": [4, now - 86400] } }, now)
check("pins first, then frecent, then groups", rows.map(r => r.sect + ":" + r.item.id).join() === "PINNED:arch.yay,FRECENT:git.st,GIT & GH:git.log", rows.map(r => r.sect + ":" + r.item.id))

rows = R.rank(items, "git lo", "KEYS", {}, now)
check("query searches every tab, best first", rows[0] && rows[0].item.id === "git.log" && rows.length === 1, rows.map(r => r.item.id))
rows = R.rank(items, "super s", "TOOLS", {}, now)
check("keys match their combos", rows.length >= 1 && rows[0].item.id === "k.shot", rows.map(r => r.item.id))
rows = R.rank(items, "screenshot", "TOOLS", {}, now)
check("keys match their description", rows.length === 1 && rows[0].item.id === "k.shot", rows.map(r => r.item.id))
rows = R.rank(items, "zzzz", "TOOLS", {}, now)
check("no match → empty", rows.length === 0, rows)
rows = R.rank(items, "gst", "TOOLS", {}, now)
check("in-order letters match (gst → git status)", rows.some(r => r.item.id === "git.st"), rows.map(r => r.item.id))

rows = R.rank(items.concat([{ id: "k.out", tab: "KEYS", group: "KEYS // SYSTEM", name: "Log out (no confirmation)", keys: ["SUPER + M"] },
                             { id: "git.tui", tab: "TOOLS", group: "GIT & GH", name: "lazygit", run: "lazygit" }]), "git", "KEYS", {}, now)
check("strewn letters do not match (git ≠ 'Log out (no confirmation)')", !rows.some(r => r.item.id === "k.out"), rows.map(r => r.item.id))
check("a query keeps each group together", R.anchors(rows).length === new Set(rows.map(r => r.sect)).size, rows.map(r => r.sect))

check("fill replaces typed placeholders", R.fill("git log -n <count>", { count: "30" }) === "git log -n '30'", R.fill("git log -n <count>", { count: "30" }))
check("fill keeps untyped placeholders", R.fill("rg <pattern> <path>", { pattern: "x" }) === "rg 'x' <path>", R.fill("rg <pattern> <path>", { pattern: "x" }))

const filled = R.invocation("printf %s <file>.png <message> <file>", { file: "summer notes", message: "it's <fine>" })
check("command arguments remain separate from Fish source", filled.command === "printf %s $argv[1].png $argv[2] $argv[3]"
    && filled.args.join("|") === "summer notes|it's <fine>|summer notes" && filled.missing.length === 0, filled)
check("blank and inherited fields remain missing", R.invocation("run <file> <constructor>", { file: "  " }).missing.join(",") === "file,constructor", null)
check("background shortcut preserves modes for interactive tools and IPC", R.runMode({ tui: true }, true) === "tui"
    && R.runMode({ kind: "ipc" }, true) === "quiet" && R.runMode({}, true) === "bg", null)

const u1 = R.bump({}, "git.log", now), u2 = R.bump(u1, "git.log", now + 10)
check("bump counts and stamps", u2.use["git.log"][0] === 2 && u2.use["git.log"][1] === now + 10, u2)
check("bump does not mutate its input", u1.use["git.log"][0] === 1, u1)
check("togglePin adds then removes", R.togglePin(R.togglePin({}, "a"), "a").pins.length === 0 && R.togglePin({}, "a").pins[0] === "a", null)
check("frecency halves weekly", Math.abs(R.frecency([8, now - 7 * 86400], now) - 4) < 1e-9, R.frecency([8, now - 7 * 86400], now))

console.log(fails ? `\n${fails} failing` : "\nall cases pass")
process.exit(fails ? 1 : 0)
