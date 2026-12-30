#!/usr/bin/env node
// shadow-check — the shadow under app windows and widgets (services/shadow/ShadowLook.js): which look a wallpaper gets, numbers
// Hyprland takes, the rule lines, a widget's own shadow, and that no borders really means none. Run: node tools/shadow-check.mjs
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { runInNewContext } from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), src = f => readFileSync(join(root, f), "utf8")
const lib = (f, names, ctx = {}) => runInNewContext(src(f).replace(/^\.pragma library/m, "").replace(/^\.import.*$/gm, "") + `\n;({ ${names} })`, { Math, Number, Array, Object, JSON, isFinite, ...ctx })
const Ok = lib("services/theme/Oklch.js", "fromOklch, toOklch")
const S = lib("services/shadow/ShadowLook.js", "LOOKS, LIMITS, look, dial, kind, colour, resolve, hyprOptions, skipped, classRegex, ruleLua, toggled, ofWidget, byItself, letters", { Ok })
const O = lib("services/hypr/HyprOptions.js", "command, validPath")
let bad = 0
const ok = (what, cond, got) => { if (!cond) { bad++; console.error("[!] " + what + (got === undefined ? "" : " · got " + JSON.stringify(got))) } }
const orange = { h: 45, c: 0.08 }, lum = c => 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

ok("a bright wallpaper gets the soft dark shadow, a dark one the halo", S.kind("auto", 0.6) === "soft" && S.kind("auto", 0.02) === "halo" && S.kind(undefined, 0.6) === "soft")
ok("a picked look stays, whatever the wallpaper", ["soft", "halo", "hard"].every(l => S.kind(l, 0.6) === l && S.kind(l, 0.01) === l))
ok("an unknown look is the default", S.look("neon") === "auto")
ok("none is none", S.resolve({ look: "off" }, 0.5, orange) === null)
ok("the soft shadow is dark, the halo light", lum(S.colour("soft", 0.6, orange)) < 0.05 && lum(S.colour("halo", 0.02, orange)) > 0.3)
ok("a hard shadow on a dark wallpaper is not dark on dark", lum(S.colour("hard", 0.02, orange)) > 0.15 && lum(S.colour("hard", 0.6, orange)) < 0.05)
const halo = Ok.toOklch(S.colour("halo", 0.02, orange)), grey = Ok.toOklch(S.colour("halo", 0.02, { h: 45, c: 0 }))
ok("the halo has the wallpaper's hue, and none on a grey one", Math.abs(halo.h - 45) < 4 && halo.c > 0.08 && grey.c < 0.01, [halo, grey])
ok("a colour without a tint is still a colour", Number.isFinite(S.colour("halo", 0.02, null).r))

for (const look of ["soft", "halo", "hard"]) for (const size of [0.1, 1, 9]) for (const strength of [0, 1, 9]) for (const drop of [-3, 1, 9]) for (const widget of [false, true]) {
    const s = S.resolve({ look, size, strength, drop }, 0.5, orange, widget), h = S.hyprOptions({}, s, (c, a) => a)
    // the limits are those of Hyprland 0.57 (src/config/values/ConfigValues.cpp)
    ok(`${look} ${size} ${strength} ${drop}: within what Hyprland takes`, h.range >= 0 && h.range <= 100 && Number.isInteger(h.range) && h.render_power >= 1 && h.render_power <= 4
        && h.scale > 0 && h.scale <= 1 && h.offset.split(" ").every(n => Math.abs(Number(n)) <= 250) && h.color > 0 && h.color <= 1 && h.color_inactive < h.color && typeof h.sharp === "boolean", h)
}
const spec = S.resolve({ look: "soft" }, 0.6, orange)
ok("only the focused window: the others get a clear shadow", S.hyprOptions({ focusedOnly: true }, spec, (c, a) => a).color_inactive === 0)
const paths = Object.keys(S.hyprOptions({}, spec, () => "x")).map(k => "decoration:shadow:" + k)
ok("every option is one Hyprland has, by a valid path", paths.every(O.validPath) && paths.map(p => p.split(":")[2]).sort().join() === "color,color_inactive,offset,range,render_power,scale,sharp", paths)

const lua = S.ruleLua({ skip: ["org.gnome.Nautilus", "a|b", "", 3, "a|b"] }, true)
ok("the shell's rule brings back what a no_shadow on every window took", /name = "chameleon-shadow", enabled = true, match = \{ class = "\.\+" \}, no_shadow = false/.test(lua[0]), lua[0])
ok("skipped apps come after it, so they win", /chameleon-shadow-skip", enabled = true/.test(lua[1]) && /no_shadow = true/.test(lua[1]))
const cls = JSON.parse(lua[1].match(/class = ("(?:[^"\\]|\\.)*")/)[1]), re = new RegExp(cls)
ok("a skipped class matches itself only", re.test("org.gnome.Nautilus") && !re.test("orgXgnome.Nautilus") && re.test("a|b") && !re.test("a") && !re.test("org.gnome.Nautilus2"), cls)
ok("the class is written so that Lua reads it", !/\\[^\\"]/.test(lua[1].replace(/\\\\/g, "")), lua[1])
ok("without shadows, no rule of ours holds", S.ruleLua({ skip: ["x"] }, false).every(l => /enabled = false/.test(l)))
ok("an app is taken out and put back", S.toggled({ skip: ["a"] }, "b", false).join() === "a,b" && S.toggled({ skip: ["a", "b"] }, "a", true).join() === "b")

const own = S.ofWidget({ shadow: "hard", shadowDrop: 1.5, x: 4 })
ok("what goes to all widgets is the shadow, whole, and nothing else", JSON.stringify(own) === JSON.stringify({ shadow: "hard", shadowSize: 1, shadowStrength: 1, shadowDrop: 1.5 }), own)
ok("only the visualiser has no shadow of its letters by itself", !S.byItself("visualizer") && S.byItself("telemetry") && S.byItself("clock") && S.byItself("lyrics"))
ok("but it gets the one that is picked", S.letters({ type: "visualizer" }, { r: 0, g: 0, b: 0 }, orange) === null && S.letters({ type: "visualizer", shadow: "soft" }, { r: 0, g: 0, b: 0 }, orange) !== null)
{ const pale = { r: 0.95, g: 0.95, b: 0.93 }, k = S.letters({ type: "clock" }, pale, orange, true)
  ok("dark words on a calm bright wallpaper cast a dark shadow, and on a busy one they keep their pale shade", k.shade.g < 0.3 && k.y > 0 && S.letters({ type: "clock" }, pale, orange, false).shade === pale) }
ok("none is none for letters too", S.letters({ type: "clock", shadow: "off" }, { r: 0, g: 0, b: 0 }, orange) === null)
ok("word widgets keep the shade they had", JSON.stringify(S.letters({ type: "lyrics" }, 0, orange)) === JSON.stringify({ shade: 0, strength: 0.85, reach: 13, lift: 8, x: 0, y: 0 }))

const D = lib("services/shadow/DeskStyle.js", "STYLES, dress, current"), same = (a, b) => JSON.stringify(a) === JSON.stringify(b)
const mixed = [{ id: "a", fill: "glass", shadow: "off" }, { id: "b", fill: "frameless" }, { id: "c", shadow: "hard" }], plain = D.dress(mixed, "shadows")
ok("only shadows: no widget has a box, and none is without a shadow", plain.every(w => w.fill === "frameless" && w.shadow !== "off") && plain[2].shadow === "hard", plain)
ok("back to boxes: each has the one it had, and what had none still has none", same(D.dress(plain, "boxes").map(w => [w.fill, w.fillWas]), [["glass", undefined], ["frameless", undefined], ["tinted", undefined]].map(r => [r[0], undefined])), D.dress(plain, "boxes"))
ok("picking the same style twice changes nothing", same(D.dress(plain, "shadows"), plain))
ok("widgets that never had a box get one", D.dress([{ fill: "frameless" }], "boxes")[0].fill === "tinted")
ok("the style is read from the desktop itself", D.current(true, [plain]) === "shadows" && D.current(true, [mixed]) === "boxes" && D.current(false, [plain]) === "borders" && D.current(true, [], "boxes") === "boxes")

const frame = src("modules/widgets/WidgetFrame.qml"), layer = src("modules/widgets/WidgetShadows.qml"), hypr = src("services/Hypr.qml"), theme = src("services/Theme.qml")
ok("a widget's shadow lies in a window of its own that Hyprland does not frost", /namespace: "chameleon-widget-shadow"/.test(layer) && /"widget-shadow"/.test(src("services/hypr/HyprGlassConfig.js")) && /mask: Region \{\}/.test(layer))
ok("in the editor the frame draws it, over the backdrop", /visible: !editing/.test(layer) && /active: root\.editing && root\.shadow !== null/.test(frame))
ok("no borders: containers, popouts, the screen frame, window frames and Hyprland's own all ask the one switch",
    /edged: lineBorder && borderSize > 0 && !ShellState\.lineless/.test(src("components/AdaptiveContainer.qml")) && /if \(ShellState\.lineless \|\| mode === "none"/.test(theme)
    && /bezelFinish\(lineless \?/.test(src("services/ShellState.qml")) && /modes\(ShellState\.geometry, ShellState\.lineless\)/.test(src("shell.qml")) && /if \(ShellState\.lineless\) tree\.general\.border_size = 0/.test(hypr))
ok("the stepped bar keeps its step without the lines", /box\.borderMode === "stepped" && box\.borderSize > 0/.test(src("components/StepBorder.qml")) && !/edged/.test(src("components/StepBorder.qml")))
ok("saved in the runtime file and sent live from the same numbers", /Shadows\.hyprOptions/.test(hypr) && /lines\.push\(\.\.\.Shadows\.ruleLua\)/.test(hypr) && /Shadows\.hyprOptions/.test(src("services/hypr/WindowShadow.qml")))

if (bad) { console.error(`shadow-check: ${bad} failed`); process.exit(1) }
console.log("shadow-check: ok")
