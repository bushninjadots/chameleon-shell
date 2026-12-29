#!/usr/bin/env node
// launcher-superpowers-check — tests modules/launcher/CalcLogic.js (`=` calculator + units) and EmojiData.js
// (`:` emoji + Nerd Font glyphs) in node:vm, the new CommandPalette prefixes/actions, and the line ceilings and
// R2–R6 contract on every file this wave touched. Dependency-free; exit code 1 on the first failure.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")
const load = (f, names) => { const o = {}; vm.runInNewContext(read(f).replace(/^\.(pragma|import)\s+.*$/gm, "") + "\n;Object.assign(O, {" + names + "})", { O: o }); return o }
let pass = 0
function ok(name, cond, detail) { assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : "")); pass++ }

// ── CalcLogic ────────────────────────────────────────────────────────────────────────────────────
const C = load("modules/launcher/CalcLogic.js", "evaluate")
const v = t => C.evaluate(t)
const is = (t, formatted) => ok("calc " + t, v(t)?.ok === true && v(t).formatted === formatted, v(t))
const bad = t => ok("calc rejects " + JSON.stringify(t), v(t)?.ok === false && typeof v(t).error === "string", v(t))
ok("empty → null", v("") === null && v("   ") === null && v(undefined) === null)
is("(1920*0.65)", "1248"); is("2+3*4", "14"); is("(2+3)*4", "20"); is("2^3^2", "512"); is("-2^2", "-4"); is("--3", "3")
is("10 % 3", "1"); is("7/2", "3.5"); is("0.1+0.2", "0.3"); is("1e3/4", "250"); is(".5*4", "2")
is("sqrt(144)", "12"); is("abs(-7.5)", "7.5"); is("round(pi, 3)", "3.142"); is("round(2.5)", "3"); is("floor(-1.5)", "-2"); is("ceil(1.2)", "2")
is("sin(0)+cos(0)", "1"); is("tan(0)", "0"); is("log(1000)", "3"); is("ln(e)", "1"); is("pi", "3.14159265359")
is("0xff", "255"); is("0b1010 + 0XF", "25"); is("3 × 4 ÷ 2", "6")
ok("value is a number", v("2*21").value === 42 && v("2*21").detail === "= 2*21")
for (const t of ["1 +", "2*(3", "(", ")", "foo(2)", "sqrt", "2 3", "1/0", "sqrt(-1)", "alert(1)", "this.constructor", "1;2", "[1]", "x = 1"]) bad(t)
ok("no eval/Function in source", !/\beval\s*\(|new\s+Function|Function\s*\(/.test(read("modules/launcher/CalcLogic.js")))
bad("(".repeat(300) + "1"); bad("1+".repeat(150) + "1")
ok("deep nesting within limit", v("(".repeat(40) + "1" + ")".repeat(40))?.formatted === "1")
// units
is("48px to rem", "3rem"); is("2.5rem in px", "40px"); is("16 px to rem", "1rem")
is("25c to f", "77 °F"); is("212 f to c", "100 °C"); is("0c to k", "273.15 K"); is("-40 f in c", "-40 °C")
is("10km to mi", "6.21371 mi"); is("1 mi to km", "1.60934 km"); is("1m to ft", "3.28084 ft"); is("10cm in in", "3.93701 in")
is("1kg to lb", "2.20462 lb"); is("1 lb to kg", "0.453592 kg")
is("2gb to mb", "2048 mb"); is("1 mb to kb", "1024 kb"); is("1024 mb in gb", "1 gb")
is("180deg to rad", "3.14159 rad"); is("1 rad to deg", "57.2958 deg")
is("255 to hex", "0xff"); is("0xff to dec", "255"); is("10 to bin", "0b1010"); is("0b1010 to dec", "10"); is("255 dec to hex", "0xff")
ok("unit detail", /^48 PX → REM/.test(v("48px to rem").detail) && /1024/.test(v("2gb to mb").detail))
bad("10km to kg"); bad("5 parsecs to km"); bad("1.5 to hex")

// ── EmojiData ────────────────────────────────────────────────────────────────────────────────────
const E = load("modules/launcher/EmojiData.js", "rankEmoji, LIST")
ok("~100 curated entries", E.LIST.length >= 90 && E.LIST.length <= 140, E.LIST.length)
ok("unique glyphs", new Set(E.LIST.map(e => e[0])).size === E.LIST.length)
ok("every entry has a title and keywords", E.LIST.every(e => e[0] && e[1] && e[2]))
const top = q => E.rankEmoji(q)[0]?.payload?.glyph
ok("rocket", top("rocket") === "🚀"); ok("fire", top("fire") === "🔥"); ok("check", top("check") === "✅"); ok("bug", top("bug") === "🐛")
ok("keyword deploy → rocket", top("deploy") === "🚀"); ok("keyword settings → gear", top("settings") === "⚙")
ok("arrow-r", top("arrow-r") === "→"); ok("git branch", top("git branch") === "🌿"); ok("case-insensitive", top("ROCKET") === "🚀")
ok("nerd font glyphs present", E.LIST.some(e => /^nf /.test(e[1]) && e[0].charCodeAt(0) >= 0xe000 && e[0].charCodeAt(0) <= 0xf8ff))
const row = E.rankEmoji("rocket")[0]
ok("row shape", row.smart === true && row.palette === "emoji" && row.kind === "EMOJI" && row.name === "🚀  rocket"
    && typeof row.sub === "string" && row.payload.title === "rocket" && typeof row.score === "number", row)
ok("empty query → 20 defaults", E.rankEmoji("").length === 20 && E.rankEmoji("")[0].payload.glyph === E.LIST[0][0])
ok("max 20 rows", E.rankEmoji("a").length <= 20)
ok("no match → []", E.rankEmoji("zzqqxx").length === 0)
const extra = [{ emoji: "🦩", name: "flamingo", keywords: ["bird", "pink"] }, { emoji: "🚀", name: "rocket", keywords: [] }]
ok("extra index searched", top.call(null, "flamingo") === undefined && E.rankEmoji("flamingo", extra)[0]?.payload.glyph === "🦩")
ok("extra keywords", E.rankEmoji("pink", extra)[0]?.payload.glyph === "🦩")
ok("extra deduped", E.rankEmoji("rocket", extra).filter(r => r.payload.glyph === "🚀").length === 1)
ok("curated before extra", E.rankEmoji("bird", [{ emoji: "🐦", name: "bird", keywords: [] }])[0].score <= 1000)

// ── CommandPalette: prefixes + 108 actions ───────────────────────────────────────────────────────
const P = load("modules/launcher/CommandPalette.js", "parsePrefix, shellActions, rankActions")
ok("= prefix", P.parsePrefix(" = 1+1").mode === "calc" && P.parsePrefix("=48px to rem").term === "48px to rem")
ok(": prefix", P.parsePrefix(":fire").mode === "emoji" && P.parsePrefix(":").term === "")
const actions = P.shellActions()
ok("111 unique actions", actions.length === 111 && new Set(actions.map(a => a.id)).size === actions.length)
for (const shape of ["fracture", "bloom", "vortex", "binary", "logogram", "nebula"])
    ok("glyph " + shape, actions.some(a => a.id === "act-glyph-" + shape && a.arg === shape))
const byId = Object.fromEntries(P.shellActions().map(a => [a.id, a]))
ok("act-keybinds", byId["act-keybinds"]?.action === "keybinds" && byId["act-keybinds"].arg === "")
ok("act-safeReset", byId["act-safeReset"]?.action === "safeReset" && byId["act-safeReset"].arg === "")
ok("act-widgetAdd-weather", byId["act-widgetAdd-weather"]?.action === "widgetAdd" && byId["act-widgetAdd-weather"].arg === "weather")

// ── providers + ContextProfile wiring (source) ─────────────────────────────────────────────────────
const prov = read("modules/launcher/LauncherProviders.qml"), ctx = read("services/ContextProfile.qml")
ok("providers import Calc + Emoji", prov.includes('import "./CalcLogic.js" as Calc') && prov.includes('import "./EmojiData.js" as Emoji'))
ok("providers copy via wl-copy argv", prov.includes('Quickshell.execDetached(["wl-copy", "--", txt])') && prov.includes('osdRequested("COPY", 1, true, txt)'))
ok("providers keybinds + safeReset", prov.includes('act === "keybinds") Ui.openDeck("KEYS", "")') && prov.includes('act === "safeReset") Ui.safeBarReset()')
    && /function safeBarReset\(\)[\s\S]*?ShellState\.set\("layout", "contextProfile", "off"\)[\s\S]*?WidgetLayoutService\.editMode = false/.test(read("services/Ui.qml"))
    && !read("modules/EssentialsHost.qml").includes('"bars.top.shape", "islands"'))   // one copy: Ui.safeBarReset()
ok("ContextProfile autoPower", /readonly property bool autoPower: \(ShellState\.layout \|\| \{\}\)\.contextAutoPower === true/.test(ctx))
ok("ContextProfile power map", ctx.includes('"power-saver"') && ctx.includes('"performance"') && ctx.includes('"balanced"')
    && ctx.includes("BentoPowerService.refresh()") && ctx.includes("BentoPowerService.select("))

// ── ceilings + R2–R6 ──────────────────────────────────────────────────────────────────────────────
for (const [f, max] of [["modules/launcher/CalcLogic.js", 350], ["modules/launcher/EmojiData.js", 350], ["modules/launcher/CommandPalette.js", 350],
                        ["modules/launcher/LauncherProviders.qml", 350], ["services/ContextProfile.qml", 200]]) {
    const s = read(f), code = s.split("\n").filter(l => !/^\s*\/\//.test(l)).join("\n")
    ok(f + " ≤ " + max + " lines", s.split("\n").length <= max, s.split("\n").length)
    ok(f + " R2 no quoted hex", !/["'`]#(?:[0-9a-fA-F]{3,4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})["'`]/.test(code))
    ok(f + " R3 no sh -c", !/["'`](?:ba|z)?sh["'`]\s*,\s*["'`]-c["'`]|["'`](?:ba|z)?sh -c\b/.test(code))
    ok(f + " R4 no literal font size", !/\bfont\.pixelSize\s*:\s*-?\d/.test(code))
    ok(f + " R5 no JSON clone", !/JSON\.parse\s*\(\s*JSON\.stringify\s*\(/.test(code))
    ok(f + " R6 no hyprctl", !/hyprctl/.test(code))
}

console.log("launcher-superpowers-check: " + pass + "/" + pass + " checks passed")
