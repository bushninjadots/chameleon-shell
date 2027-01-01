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
const O = lib("services/hypr/HyprOptions.js", "command, validPath, toLua")
const S = lib("services/shadow/ShadowLook.js", "LOOKS, LIMITS, look, dial, kind, colour, resolve, hyprOptions, skipped, classRegex, ruleLua, toggled, ofWidget, byItself, letters, together, frostFrom, forPanel, FROST, forPart, PARTS, PANELS", { Ok, Options: O })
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
ok("under a panel the halo stays nearly grey, still lighter than a dark wallpaper", Ok.toOklch(S.colour("halo", 0.02, orange, true)).c < 0.04 && lum(S.colour("halo", 0.02, orange, true)) > 0.1)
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
ok("what goes to all widgets is the shadow, whole, and nothing else", JSON.stringify(own) === JSON.stringify({ shadow: "hard", shadowSize: 1, shadowStrength: 1, shadowDrop: 1.5, shadowSide: 0 }), own)
ok("only the visualiser has no shadow of its letters by itself", !S.byItself("visualizer") && S.byItself("telemetry") && S.byItself("clock") && S.byItself("lyrics"))
ok("but it gets the one that is picked", S.letters({ type: "visualizer" }, { r: 0, g: 0, b: 0 }, orange) === null && S.letters({ type: "visualizer", shadow: "soft" }, { r: 0, g: 0, b: 0 }, orange) !== null)
{ const pale = { r: 0.95, g: 0.95, b: 0.93 }, k = S.letters({ type: "clock" }, pale, orange, true)
  ok("dark words on a calm bright wallpaper cast a dark shadow, and on a busy one they keep their pale shade", k.shade.g < 0.3 && k.y > 0 && S.letters({ type: "clock" }, pale, orange, false).shade === pale) }
ok("none is none for letters too", S.letters({ type: "clock", shadow: "off" }, { r: 0, g: 0, b: 0 }, orange) === null)
ok("word widgets keep the shade they had", JSON.stringify(S.letters({ type: "lyrics" }, 0, orange)) === JSON.stringify({ shade: 0, strength: 0.85, reach: 13, lift: 8, x: 0, side: 0, y: 0 }))

const D = lib("services/shadow/DeskStyle.js", "STYLES, EDGES, lined, edged, mixed, dress, current"), same = (a, b) => JSON.stringify(a) === JSON.stringify(b)
const mixed = [{ id: "a", fill: "glass", shadow: "off" }, { id: "b", fill: "frameless" }, { id: "c", shadow: "hard" }], plain = D.dress(mixed, "shadows")
ok("only shadows: no widget has a box, and none is without a shadow", plain.every(w => w.fill === "frameless" && w.shadow !== "off") && plain[2].shadow === "hard", plain)
ok("back to boxes: each has the one it had, and what had none still has none", same(D.dress(plain, "boxes").map(w => [w.fill, w.fillWas]), [["glass", undefined], ["frameless", undefined], ["tinted", undefined]].map(r => [r[0], undefined])), D.dress(plain, "boxes"))
ok("picking the same style twice changes nothing", same(D.dress(plain, "shadows"), plain))
ok("widgets that never had a box get one", D.dress([{ fill: "frameless" }], "boxes")[0].fill === "tinted")
ok("the style is read from the desktop itself", D.current(true, [plain]) === "shadows" && D.current(true, [mixed]) === "boxes" && D.current(false, [plain]) === "borders" && D.current(true, [], "boxes") === "boxes")

const L = lib("services/shadow/ShadowLight.js", "LIGHTS, MOODS, light, mood, sun, away, live, forWindows, liveLetters, part, closed, packed, pulse")
const defaults = src("services/state/LayoutState.qml").match(/shadows: \{[^}]*light: "(\w+)", part: (\w+), rise: (\w+), music: (\w+)/)
ok("a new desktop is alive, and each name is its own mix", defaults && L.mood({ light: defaults[1], part: defaults[2] === "true", rise: defaults[3] === "true", music: defaults[4] === "true" }) === "alive"
    && ["still", "gentle", "alive"].every(m => L.mood(L.MOODS[m]) === m) && L.mood({ light: "day" }) === "" && L.light("disco") === "mouse")
const morning = L.sun(7), noon = L.sun(12), evening = L.sun(17), night = L.sun(2)
ok("long shadows to the right in the morning, short at noon, long to the left in the evening, faint at night", morning.x > 40 && evening.x < -40 && Math.abs(noon.x) < 1 && noon.y > 0 && noon.far < morning.far && night.night && night.x === 0, [morning, noon, evening, night])
ok("no hour throws a shadow further than Hyprland takes", Array.from({ length: 96 }, (_, i) => L.forWindows(spec, L.sun(i / 4), 2)).every(s => Number.isInteger(s.x) && Number.isInteger(s.y) && Math.abs(s.x) <= 250 && Math.abs(s.y) <= 250))
ok("a halo under a window stays all around it", L.forWindows(S.resolve({ look: "halo" }, 0.02, orange), morning, 1).x === 0)
const left = L.away(0, 500, 600, 500), near = L.away(590, 500, 600, 500), on = S.resolve({ look: "soft" }, 0.6, orange, true)
ok("the shadow falls away from the mouse, further the further it is", left.x > near.x && near.x > 0 && Math.abs(left.y) < 0.01 && L.away(600, 500, 600, 500).x === 0, [left, near])
ok("nothing moves when the light is above and nothing else happens", L.live(on, null, 1, 0, 0) === on && L.live(null, left, 1, 1, 1) === null && L.liveLetters(null, left, 1, 1, 1) === null)
ok("a risen widget's shadow is wider and paler, a beat makes it wider and darker", L.live(on, null, 1, 1, 0).range > on.range && L.live(on, null, 1, 1, 0).alpha < on.alpha && L.live(on, null, 1, 0, 1).range > on.range && L.live(on, null, 1, 0, 1).alpha > on.alpha)
{ let h = []; for (let i = 0; i < 40; i++) h = L.part(h, i * 30, 100, 0.016)
  ok("the mouse leaves a trail of at most eight holes, the newest under it", h.length === 8 && h[0][0] === 1170 && !L.closed(h), h)
  for (let i = 0; i < 300; i++) h = L.part(h, 1170, 100, 0.016)
  ok("and they close once it stands still, but for the one under it", h.length === 1 && L.closed(h) && h[0][2] === 0.8, h)
  const m = L.packed([[1, 2, 0.5]], 0); ok("a hole is a column of the matrix the shader reads", m.length === 16 && m[0] === 1 && m[4] === 2 && m[8] === 0.5 && m[1] === 0, m) }
{ let p = { slow: 0, beat: 0 }; for (let i = 0; i < 200; i++) p = L.pulse(p, 0.5, 0.033)
  const calm = p.beat; p = L.pulse(p, 0.9, 0.033); ok("the shadows answer the beat, not how loud a song is", calm < 0.05 && p.beat > 0.5 && p.beat <= 1, [calm, p.beat]) }
{ const all = { look: "hard", size: 1.5 }, mine = S.together({ id: "a", shadowSize: 0.5 }, all), own = S.together({ shadow: "halo" }, all)
  ok("a widget has the one look for all unless it has its own, and its dials work on top", mine.shadow === "hard" && mine.shadowSize === 0.75 && mine.id === "a" && own.shadow === "halo" && S.together(undefined, all).shadow === "hard") }

const frame = src("modules/widgets/WidgetFrame.qml"), layer = src("modules/widgets/WidgetShadows.qml"), hypr = src("services/Hypr.qml"), theme = src("services/Theme.qml")
ok("a widget's shadow lies in a window of its own that Hyprland does not frost", /namespace: "chameleon-widget-shadow"/.test(layer) && /"widget-shadow"/.test(src("services/hypr/HyprGlassConfig.js")) && /mask: Region \{\}/.test(layer))
ok("in the editor the frame draws it, over the backdrop", /visible: !editing/.test(layer) && /active: root\.editing && root\.shadow !== null/.test(frame))
const light = src("services/ShadowLight.qml")
ok("the light rests with the mouse, with less motion and without widgets", /if \(there && \(!root\.parts \|\| SLi\.closed\(root\.holes\)\)\) running = false/.test(light) && /calm: Theme\.reducedMotion \|\| ShellState\.safeMode/.test(light)
    && /wanted: users > 0 && \(follows \|\| parts\)/.test(light) && /lit: !editing && frames\.length > 0 && Hypr\.activeWindow\?\.fullscreen !== true/.test(layer))
ok("no borders: containers, popouts, the screen frame, window frames and Hyprland's own ask the switch of their part",
    /edged: lineBorder && borderSize > 0 && !lineless/.test(src("components/AdaptiveContainer.qml")) && /if \(ShellState\.barLineless \|\| mode === "none"/.test(theme)
    && /bezelFinish\(frameLineless \?/.test(src("services/ShellState.qml")) && /modes\(ShellState\.geometry, ShellState\.windowLineless\)/.test(src("shell.qml")) && /borderSize: ShellState\.windowLineless \? 0 :/.test(hypr) && /ShellState\.windowLineless/.test(hypr))
{ const none = { lines: false }, bar = Object.assign({}, none, D.edged(none, "bar", true)), at = s => D.EDGES.filter(p => D.lined(s, p)).join()
  ok("a border on the bar and none on the windows", at(none) === "" && at(bar) === "bar" && D.mixed(bar) && !D.mixed(none), bar)
  const all = D.EDGES.reduce((s, p) => Object.assign({}, s, D.edged(s, p, true)), none)
  ok("once every part has one it is the one switch again", all.lines === true && Object.keys(all.edges).length === 0 && at({ lines: true, edges: { windows: false } }) === "bar,frame,widgets,panels")
  const old = { lines: false, edges: { bar: true, windows: false, widgets: false, panels: false } }, off = Object.assign({}, old, D.edged(old, "bar", false))
  ok("the screen frame has its own border: it goes with the bar until it is chosen, and then stays", D.lined(old, "frame") && at(off) === "frame", off) }
const barBoxes = ["DynamicBar", "SideRailBar", "bar/SectionStrip", "bar/PrismStrip", "bar/PrismPlate", "bar/RailIsland", "bar/DynamicPillHost", "bar/BarModuleSlot", "bar/ExpanderModule", "island/IslandPopup", "bento/BentoSlab"]
ok("the bars and what grows out of them ask the bar's switch, widgets their own", barBoxes.every(f => /onBar: true/.test(src("modules/" + f + ".qml"))) && /lineless: ShellState\.widgetLineless/.test(frame))
ok("the stepped bar keeps its step without the lines", /box\.borderMode === "stepped" && box\.borderSize > 0/.test(src("components/StepBorder.qml")) && !/edged/.test(src("components/StepBorder.qml")))
ok("saved in the runtime file and sent live from the same numbers", /Shadows\.hyprOptions/.test(hypr) && /lines\.push\(\.\.\.Shadows\.ruleLua\)/.test(hypr) && /Shadows\.hyprOptions/.test(src("services/hypr/WindowShadow.qml")))

// ── bars and panels ── the frost of the glass starts above their shadow and below their own opacity
ok("the frost starts between a panel and its shadow", S.frostFrom([0.92, 0.78, null, undefined]) === 0.41 && S.frostFrom([0.3, 0.9]) === 0.22 && S.frostFrom([0]) === S.FROST && S.frostFrom([]) <= 0.41)
for (const look of ["soft", "halo"]) for (const strength of [0.2, 1, 1.6]) for (const low of [0.92, 0.4, 0.1]) {
    const line = S.frostFrom([low]), s = S.forPanel(S.resolve({ look, strength }, 0.5, orange, "panel"), line), at = 1 - (1 - 0.93 * s.alpha) * (1 - s.near)
    ok("a panel's shadow is never frosted", at < line, [look, strength, low, at, line])
}
{ const s = S.resolve({ look: "soft" }, 0.5, orange, "panel"); ok("without blur a panel's shadow is as dark as chosen", S.forPanel(s, 1).alpha === s.alpha); ok("no look, no shadow", S.forPanel(S.resolve({ look: "off" }, 0.5, orange, "panel"), 0.4) === null) }
// ── one part of the desktop with a shadow of its own ──
{ const all = { look: "auto", size: 1.2, strength: 1, drop: 1, side: 0.5, skip: ["x"], parts: { bar: { look: "hard", strength: 1.5, side: -1 }, words: { size: 1.4 } } }
  const bar = S.forPart(all, "bar"), dock = S.forPart(all, "dock"), words = S.forPart(all, "words")
  ok("a part's own look wins, and its sliders work on top of those for all", bar.look === "hard" && bar.size === 1.2 && bar.strength === 1.5 && bar.side === -0.5 && words.look === "auto" && words.size === 1.2 * 1.4, bar)
  ok("a part without anything of its own is as all", dock.look === "auto" && dock.size === 1.2 && dock.side === 0.5 && dock.skip[0] === "x", dock)
  ok("no shadow for all, but one for the part that asks", S.forPart({ look: "off" }, "bar").look === "off" && S.forPart({ look: "off", parts: { bar: { look: "soft" } } }, "bar").look === "soft")
  const old = { panels: false }
  ok("the older switch for bars and panels still counts, until a part chooses", S.PANELS.every(p => S.forPart(old, p).look === "off") && S.forPart(old, "windows").look === "auto" && S.forPart({ ...old, parts: { bar: { look: "auto" } } }, "bar").look === "auto")
  for (const look of ["soft", "halo", "hard"]) { const at = side => S.resolve({ look, side }, 0.5, orange, "panel").x; ok("sideways goes left and right", at(-1) < at(0) && at(1) > at(0) && at(1) - at(0) === at(0) - at(-1), look) }
  const s = S.resolve({ look: "soft", side: 1 }, 0.5, orange, true), lit = L.live(s, { x: -40, y: 10, far: 0.5 }, 1, 0, 0)
  ok("the light moves the shadow, and sideways stays on top", lit.x === -40 + s.side && s.side > 0, lit.x)
  const files = ["DynamicBar", "SideRailBar", "CornerDock", "island/IslandPopup", "BentoControlCenter", "launcher/LauncherWindow", "notif/NotifToasts", "essentials/AppDock"].map(f => src(`modules/${f}.qml`).match(/(?:Panel|Bar)Shadows \{ part: "(\w+)"/)?.[1])
  ok("every window says which part it is", files.every(p => S.PANELS.includes(p)) && new Set(files).size === 6, files)
  const map = src("modules/customizer/ShadowMap.qml"); ok("every part can be clicked", S.PARTS.every(p => map.includes(`id: "${p}"`))) }
// ── the list of what casts must not hang on where it is, nor on the map it makes: that ran for ever (one core busy at rest) ──
{ const panel = src("components/PanelShadows.qml"), shows = panel.match(/function shows\(item\) \{[\s\S]*?\n    \}/)?.[0] || ""
  ok("the list of casters asks only what shows", /readonly property var here: .*root\.shows\(c\)/.test(panel) && shows !== "" && !/moves|\.x\b|\.y\b|width|height|scale/.test(shows))
  ok("the map of transforms is replaced only when it changed", /if \(!same\) moves = found/.test(panel)) }
if (bad) { console.error(`shadow-check: ${bad} failed`); process.exit(1) }
console.log("shadow-check: ok")
