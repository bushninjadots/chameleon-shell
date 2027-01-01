#!/usr/bin/env node
// frames-check — window focus frame contract.
// Runs every preset through the shell's own StateHelpers.merge over GeometryState defaults, then asks
// modules/WindowFocusRules.js what the overlay draws. Run: node tools/frames-check.mjs  (exit 1 on failure)
import { readFileSync, readdirSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const lib = (rel, names) => { const o = {}; vm.runInNewContext((/StateValidator/.test(rel) ? validatorSource() : readFileSync(root + rel, "utf8")).replace(/^\.pragma library\s*$/m, "").replace(/^\.import .*$/gm, "") + "\n;Object.assign(o, { " + names.join(", ") + " })", { o, Math, Object, Number, String, Array, JSON }); return o }
const H = lib("services/state/StateHelpers.js", ["merge"])
const G = Object.assign(lib("components/Geometry.js", ["keyline", "panelBorder"]), lib("components/BezelFinish.js", ["bezelFinish"]))
const W = lib("modules/WindowFocusRules.js", ["modes", "hidesFrames", "chipPlacement", "obstacleAbove", "framedClients", "dragCandidate", "frameWorkspace", "effectivePad", "frameRadius", "settleMs", "frameHoles", "litEdge", "urgentAfter", "bareAddress"])
const gsrc = readFileSync(root + "services/state/GeometryState.qml", "utf8")
const defaults = vm.runInNewContext("(" + gsrc.slice(gsrc.indexOf("defaults: (") + 10, gsrc.indexOf("\n    })", gsrc.indexOf("defaults: (")) + 7) + ")")

let fails = 0
const ok = (name, cond, got) => { if (!cond) { fails++; console.log("FAIL " + name + (got === undefined ? "" : "  got: " + JSON.stringify(got))) } }

// what each preset asks for (its own look): quiet presets get a hairline and nothing on unfocused windows
const intent = {
    "classic-island": ["hairline", "none"],
    "cutout-prism": ["hairline", "none"], "prism-wings": ["hairline", "none"],
    "glass-pills": ["hairline", "none"], "minimal-islands": ["hairline", "none"], "rounded-islands": ["hairline", "none"],
    "floating-islands": ["hairline", "none"], "pills": ["hairline", "none"], "centre-pill": ["hairline", "none"],
    "straight": ["hairline", "none"], "notch": ["hairline", "none"],
    // ported from the pen.dev sandbox (their own presets/*.json frame block)
    "neon-noir": ["glow", "none"]
}
const quiet = new Set(["classic-island", "cutout-prism", "prism-wings", "glass-pills", "minimal-islands", "rounded-islands", "floating-islands", "pills", "centre-pill", "straight", "notch"])
for (const f of readdirSync(root + "presets").filter(f => f.endsWith(".json"))) {
    const name = f.replace(/\.json$/, ""), p = JSON.parse(readFileSync(root + "presets/" + f, "utf8"))
    const g = H.merge(defaults, p.geometry || {}), m = W.modes(g)
    const want = intent[name]
    ok(name + ": known preset", !!want)
    if (!want) continue
    ok(name + ": draws " + want[0], m.active === want[0], m.active)
    ok(name + ": unfocused " + want[1], (m.showUnfocused ? m.unfocused : "none") === want[1], [m.unfocused, m.showUnfocused])
    if (quiet.has(name)) ok(name + ": quiet (no tag, no coords)", !m.showTab && !m.showCoords, [m.showTab, m.showCoords])
    ok(name + ": explicit frame block", !!(p.geometry && p.geometry.frame && p.geometry.frame.activeFrameMode))
}
// WF-06: an open special workspace (scratchpad) is what's on screen, so its windows get the frames
ok("special workspace wins", W.frameWorkspace(3, "special:scratch") === "special:scratch", W.frameWorkspace(3, "special:scratch"))
ok("no special: regular workspace", W.frameWorkspace(3, "") === 3 && W.frameWorkspace(3, undefined) === 3)
// Hyprland 0.57 (captured): special workspaces have no id, only address/name
const sc = [{ class: "a", workspace: { address: "1", id: 1, type: "normal", name: "1" } },
            { class: "s", workspace: { address: "special:scratch", type: "special", name: "special:scratch" } }]
ok("special: only the scratchpad window is framed", W.framedClients(sc, "special:scratch").map(c => c.class).join() === "s", W.framedClients(sc, "special:scratch").map(c => c.class))
ok("regular: special window not framed", W.framedClients(sc, 1).map(c => c.class).join() === "a", W.framedClients(sc, 1).map(c => c.class))
ok("name '1' never matches id 1 the wrong way", W.framedClients([{ class: "x", workspace: { name: "special:1" } }], 1).length === 0)
// WF-09: a tiled window's frame stays inside its half of the gap (gaps_in 6 -> 5); floating keeps the full pad
ok("tiled pad clamps to gaps_in - 1", W.effectivePad(12, 6, false) === 5, W.effectivePad(12, 6, false))
ok("small pad untouched", W.effectivePad(3, 6, false) === 3)
ok("floating keeps its pad", W.effectivePad(12, 6, true) === 12)
ok("pad never below 1 when gaps_in is 0/1", W.effectivePad(6, 0, false) === 1 && W.effectivePad(6, 1, false) === 1, [W.effectivePad(6, 0, false), W.effectivePad(6, 1, false)])
// WF-04: round frames are concentric with Hyprland's window corners (rounding + pad); chamfer frames and unlinked keep theirs
ok("round: concentric rounding + pad", W.frameRadius(4, 6, true, 0, 10) === 10, W.frameRadius(4, 6, true, 0, 10))
ok("square windows -> square frame", W.frameRadius(0, 6, true, 0, 10) === 0)
ok("chamfer style keeps given radius", W.frameRadius(4, 6, true, 8, 10) === 10)
ok("unlinked keeps given radius", W.frameRadius(4, 6, false, 0, 3) === 3)
ok("concentric radius capped at 24", W.frameRadius(20, 12, true, 0, 0) === 24)
// WF-16: delegates are keyed by window address, so closing one window doesn't re-target the others' frames
const ovsrc = readFileSync(root + "modules/WindowFocusOverlay.qml", "utf8")
ok("overlay delegates keyed by addr", /ScriptModel\s*\{[^}]*values:\s*win\.wins\.map\(/.test(ovsrc) && !/model:\s*win\.wins\.length/.test(ovsrc))
// WF-07: frames step aside while Hyprland animates windows/workspaces (goal geometry arrives ~0.5 s early)
ok("workspace switch settles for the animation", W.settleMs("workspacev2", { enabled: true, speed: 1.0 }) === 500, W.settleMs("workspacev2", { enabled: true, speed: 1.0 }))
ok("faster animations settle sooner", W.settleMs("movewindowv2", { enabled: true, speed: 2.0 }) < 500)
ok("open/close/float/fullscreen settle", ["openwindow", "closewindow", "changefloatingmode", "fullscreen"].every(e => W.settleMs(e, {}) > 0))
ok("focus change does not hide frames", W.settleMs("activewindowv2", { enabled: true }) === 0)
ok("animations off: never hide", W.settleMs("workspacev2", { enabled: false, speed: 1 }) === 0)
// two-tone hairline (inspiration #2, V-07, WF-19): a dark keyline 1px past each side of thin light borders,
// so they hold on cream wallpapers as well as dark ones; not on coloured or decorative borders
ok("hairline gets a keyline half a pixel past each side", G.keyline("hairline", 1, false).width === 2 && G.keyline("hairline", 1, false).alpha > 0.3, G.keyline("hairline", 1, false))
ok("double-bevel outer line gets one too, at the border size (no 1.5px floor)", G.keyline("double-bevel", 1, false).width === 2)
ok("accent/glow/legacy brackets/none: no keyline", ["accent", "glow", "brackets", "none", "stepped", "dashed"].every(m => G.keyline(m, 1, false).width === 0))
ok("zero-width border: no keyline", G.keyline("hairline", 0, false).width === 0)
ok("selected (signal) line: no keyline", G.keyline("hairline", 1, true).width === 0)
// WF-06 / WF-17: holes the frame layer is masked with (screen-local rects), so frames never draw over a floating
// window above them, and a window scrolled past the screen edge gets no fake closed side
const tiled = { addr: "t", x: 100, y: 100, w: 800, h: 600, floating: false }
const flo = { addr: "f", x: 300, y: 300, w: 300, h: 200, floating: true }
const far = { addr: "g", x: 1500, y: 100, w: 200, h: 100, floating: true }
ok("floating window over a tiled frame is a hole", JSON.stringify(W.frameHoles([tiled, flo], 6, 1920, 1080)) === JSON.stringify([{ x: 300, y: 300, w: 300, h: 200 }]), W.frameHoles([tiled, flo], 6, 1920, 1080))
ok("floating window touching no frame: no hole", W.frameHoles([tiled, far], 6, 1920, 1080).length === 0, W.frameHoles([tiled, far], 6, 1920, 1080))
ok("no floating windows: no holes (mask stays off)", W.frameHoles([tiled], 6, 1920, 1080).length === 0)
const off = { addr: "s", x: 1500, y: 100, w: 800, h: 600, floating: false }   // scrolled half off the right edge
const cut = W.frameHoles([off], 6, 1920, 1080)
ok("scrolled past the right edge: a strip opens that side", cut.length === 1 && cut[0].x >= 1910 && cut[0].x + cut[0].w >= 1920 && cut[0].y <= 94 && cut[0].y + cut[0].h >= 706, cut)
ok("scrolled past the left edge too", W.frameHoles([{ addr: "l", x: -300, y: 100, w: 800, h: 600, floating: false }], 6, 1920, 1080).some(h => h.x === 0), W.frameHoles([{ addr: "l", x: -300, y: 100, w: 800, h: 600, floating: false }], 6, 1920, 1080))
// FR-12: popups (HudFrame: launcher, notifications, toasts) speak the preset's border language like Bento / SYS.CFG do
ok("double-bevel preset: panels bevel too", G.panelBorder("double-bevel") === "double-bevel")
ok("legacy brackets border: plain hairline chassis", G.panelBorder("brackets") === "hairline")
ok("dashed / glow / accent pass through", ["dashed", "glow", "accent"].every(b => G.panelBorder(b) === b))
ok("stepped never dents a panel", G.panelBorder("stepped") === "hairline")
ok("none / unknown -> hairline", G.panelBorder("none") === "hairline" && G.panelBorder(undefined) === "hairline")
// defaults on their own are quiet
const d = W.modes(defaults)
ok("defaults: hairline, no unfocused, no tag, no coords", d.active === "hairline" && !d.showUnfocused && !d.showTab && !d.showCoords, d)
ok("unfocused frames follow the frame block only", W.modes(H.merge(defaults, { frame: { unfocusedFrameMode: "none" } })).showUnfocused === false)
ok("legacy unfocused ticks draw a hairline", W.modes(H.merge(defaults, { frame: { unfocusedFrameMode: "ticks" } })).unfocused === "hairline")
ok("legacy clamps / brackets fall back to a hairline frame", W.modes({ windowFocus: { mode: "clamps" }, frame: {} }).active === "hairline" && W.modes({ frame: { activeFrameMode: "brackets" } }).active === "hairline")
// fullscreen vs maximized (Hyprland 0.57 clients[].fullscreen: 1 maximized, 2 fullscreen)
const cl = fs => [{ workspace: { id: 1 }, fullscreen: fs }, { workspace: { id: 1 }, fullscreen: 0 }]
ok("maximized keeps frames", W.hidesFrames(cl(1), 1) === false)
ok("fullscreen hides frames", W.hidesFrames(cl(2), 1) === true)
ok("other workspace's fullscreen doesn't hide", W.hidesFrames(cl(2), 3) === false)
// windows hidden behind a maximized one get no frame (they would draw over it); floating ones stay (they sit above)
const mx = [{ address: "a", workspace: { id: 1 }, fullscreen: 1 }, { address: "b", workspace: { id: 1 }, fullscreen: 0 }, { address: "c", workspace: { id: 1 }, fullscreen: 0, floating: true }, { address: "d", workspace: { id: 2 }, fullscreen: 0 }]
ok("maximized: frame it and floating windows only", JSON.stringify(W.framedClients(mx, 1).map(c => c.address)) === JSON.stringify(["a", "c"]), W.framedClients(mx, 1).map(c => c.address))
ok("no maximized window: every window on the workspace", W.framedClients(mx.slice(1), 1).length === 2)
// WF-08: polling only while a floating window can be dragged (tiled changes arrive as Hyprland events)
ok("tiled only: nothing to watch", W.dragCandidate([{ floating: false, focused: true }, { floating: false }]) === null)
ok("a focused floating window: watch it for drags", W.dragCandidate([{ floating: false }, { addr: "0x3", floating: true, focused: true }]).addr === "0x3")
ok("a floating window without focus can't be dragged: nothing to watch", W.dragCandidate([{ floating: false, focused: true }, { floating: true, focused: false }]) === null)
ok("nothing framed: nothing to watch", W.dragCandidate([]) === null)
// chips never inside a window: above the frame when there is room, otherwise hidden
ok("chip above when room", W.chipPlacement(200, 40, 14) === "above")
ok("chip hidden when the frame hugs the bar", W.chipPlacement(48, 40, 14) === "hidden")
// the nearest thing above a frame is the bar or the window stacked above it (vertical split: 12px gap → no chip)
const top = { x: 30, y: 56, w: 860, h: 446 }, bottom = { x: 30, y: 514, w: 860, h: 446 }, side = { x: 900, y: 56, w: 400, h: 900 }
ok("obstacle above the top window is the bar", W.obstacleAbove(top, [top, bottom, side], 40) === 40)
ok("obstacle above the lower window is the window above it", W.obstacleAbove(bottom, [top, bottom, side], 40) === 502)
ok("a side-by-side window is not above", W.obstacleAbove(side, [top, bottom, side], 40) === 40)
ok("vertical split: no chip on the lower window", W.chipPlacement(bottom.y - 6, W.obstacleAbove(bottom, [top, bottom], 40), 14) === "hidden")

// semantic colour contract (DESIGN.md): warning = faults only, hazard stripes = faults only
const src = rel => readFileSync(root + rel, "utf8")
// BAR › SCREEN FRAME, WINDOWS › BORDERS and WINDOWS › LAYOUT/LOOK: the cards on them
const framesSrc = () => ["ScreenFrameCard", "WindowFramesCard", "FrameModeCard", "ScreenFrameFinish"].map(n => src("modules/customizer/" + n + ".qml")).join("\n")
const hyprCardsSrc = () => ["HyprTab", "WindowLayoutCard", "ScrollingLayoutCard", "DwindleMasterCard", "WorkspaceLayoutsCard", "WindowEffectsCard", "WindowBordersCard"].map(n => src("modules/customizer/" + n + ".qml")).join("\n")
ok("focus overlay colour picker doesn't offer WARN", !/OVERLAY COLOR[\s\S]{0,200}v: "warning"/.test(framesSrc()))
ok("Hyprland active border picker doesn't offer WARN", !/v: "warning"/.test(hyprCardsSrc()))
ok("stepped border draws no hazard stripes", !/HazardBar\s*\{[^}]*borderMode === "stepped"/.test(src("components/AdaptiveContainer.qml")))
ok("double-bevel corner ticks follow the line colour", !/double-bevel" && root.borderSize > 0 && root.effSkew === 0 \? root.resolvedAccent/.test(src("components/AdaptiveContainer.qml")))

// FR-04: every glass panel/popup layer is blurred by Hyprland (full-screen click-through layers are not)
const hyprSrc = src("services/Hypr.qml")
const glassCfgSrc = src("services/hypr/HyprGlassConfig.js")
const sharedRule = (glassCfgSrc.match(/var BLUR_NAMESPACE_REGEX = "(\^chameleon-[^"]+)"/) || [])[1] || ""
ok("Hypr.qml uses GlassCfg.BLUR_NAMESPACE_REGEX for lua and classic blur rules", /GlassCfg\.BLUR_NAMESPACE_REGEX/.test(hyprSrc))
const luaRule = sharedRule
const keyRule = sharedRule
for (const ns of ["bar", "bottom-bar", "cfg", "edit", "inspector", "toast", "toasts", "launcher", "notifications", "deck", "osd", "power", "privacy", "setups", "capture", "wallpaper"]) {
    ok("blur rule (lua) covers chameleon-" + ns, new RegExp(luaRule).test("chameleon-" + ns), luaRule)
    ok("blur rule (classic) covers chameleon-" + ns, new RegExp(keyRule).test("chameleon-" + ns), keyRule)
}
for (const ns of ["bezel", "decals", "focus", "hudframes"]) ok("no blur on full-screen layer chameleon-" + ns, !new RegExp(luaRule).test("chameleon-" + ns))

// V-01: bar section strips clear the bezel's cockpit corner caps (fused) and corner reach (tabs)
const BG = lib("modules/bar/BarGeometry.js", ["stripInset", "floatOffset", "frameEdges", "rimFor"])
ok("fused strips start at the bar box (no corner caps to clear)", BG.stripInset("fused", true, 16, 8, 0) === 16)
ok("fused without cockpit: at the rim", BG.stripInset("fused", true, 16, 8, 0, 0) === 16)
ok("tabs keep their 24px corner clearance", BG.stripInset("tabs", false, 16, 8, 0, 0) === 40)
ok("floating: inset + rim", BG.stripInset("floating", false, 16, 8, 14, 0) === 22)
// FR-02: a floating bar keeps the same gap from the rim on every side: horizontally the side rim (bezel width),
// vertically that edge's own rim (4px in floating), not the side rim
ok("floating offsets follow each rim", JSON.stringify(BG.floatOffset("floating", 14, 4)) === JSON.stringify({ x: 14, y: 4 }))
ok("not floating: no offsets", JSON.stringify(BG.floatOffset("fused", 14, 26)) === JSON.stringify({ x: 0, y: 0 }))


// FR-01: the bezel plate takes the bar's finish (fill/opacity/border) unless the bezel block sets its own
{
    const F = G.bezelFinish
    const hud = F({}, { fill: "gradient", border: "glow", opacity: 0.95 })
    ok("FR-01 hud-max plate is a gradient with a glow rim", hud.fill === "gradient" && hud.border === "glow" && hud.opacity === 0.95, hud)
    ok("FR-01 wireframe plate stays empty", F({}, { fill: "none", border: "hairline" }).fill === "none")
    ok("FR-01 tactical double-bevel reaches the plate", F({}, { fill: "solid", border: "double-bevel" }).border === "double-bevel")
    ok("FR-01 bezel block overrides the bar", F({ fill: "solid", border: "hairline", opacity: 1 }, { fill: "gradient", border: "glow" }).fill === "solid")
    ok("FR-01 island-only borders fall back to a rim", ["brackets", "stepped", "dashed"].every(b => F({}, { border: b }).border === "hairline"))
    const shell = { border: "glow", accent: "decor", borderColor: "text" }
    const bar = { border: "glow", borderColor: "muted" }
    ok("screen border matches shell color with or without attached bars", F({}, {}, shell).borderColor === "text" && F({}, bar, shell).borderColor === "text")
    ok("clearing shell border color restores the shell accent", F({}, bar, { ...shell, borderColor: "" }).borderColor === "decor")
    ok("legacy screen color survives until explicitly switched to Match shell", F({ borderColor: "muted" }, bar, shell).borderColor === "muted"
        && F({ borderColorMode: "shell", borderColor: "muted" }, bar, shell).borderColor === "text")
    ok("theme and custom color modes remain independent", F({ borderColorMode: "theme", borderThemeColor: "hairline" }, bar, shell).borderColor === "hairline"
        && F({ borderColorMode: "custom", borderCustomColor: "#123456" }, bar, shell).borderColor === "#123456")
    ok("invalid custom color falls back to shell color", F({ borderColorMode: "custom", borderCustomColor: "#12" }, bar, shell).borderColor === "text")
    ok("screen border width remains independent and clamped", F({}, bar, shell).borderWidth === 1 && F({ borderWidth: 20 }, bar, shell).borderWidth === 4)
    const win = { width: 1 }
    ok("frame matches the focused window by default, colour and width", F({ borderWidth: 3 }, bar, shell, win).borderColor === "window" && F({ borderWidth: 3 }, bar, shell, win).borderWidth === 1)
    ok("another colour source keeps its own width", F({ borderColorMode: "shell", borderWidth: 3 }, bar, shell, win).borderWidth === 3)
    ok("Match shell without a shell colour is the bars' rim line, not grey", F({ borderColorMode: "shell" }, {}, { border: "hairline" }, win).borderColor === "rimLine")
    ok("screen fill color is independent of border color", F({ fillColor: "surface" }, bar, shell).fillColor === "surface")
    const d = F({}, {})
    ok("FR-01 nothing set: opaque solid plate with a hairline rim (old look)", d.fill === "solid" && d.border === "hairline" && d.opacity === 1, d)
    ok("FR-01 border colour and accent carry over", F({}, { borderColor: "muted", accent: "nominal" }).borderColor === "muted" && F({}, { accent: "nominal" }).accent === "nominal")
}

// FR-05 / FR-06 / V-10: vermilion (Theme.signal) is for focus and selection; decoration uses Theme.decor
{
    const th = src("services/Theme.qml")
    ok("decor token exists", /readonly property color decor:/.test(th))
    ok("decor is a named colour", /name === "decor"\) return decor/.test(th))
    ok("accent/glow borders default to wallpaper rim (not signal)", /namedColor\(accentName, Theme\.rim\)/.test(src("components/AdaptiveContainer.qml")))
    ok("panel header tab defaults to decor", /namedColor\(accentName, Theme\.decor\)/.test(src("components/HudFrame.qml")))
    ok("corner brackets are gone", !/CornerBrackets/.test(src("components/HudFrame.qml") + src("components/AdaptiveContainer.qml") + src("modules/WindowFocusOverlay.qml")))
    ok("bezel corner caps are not signal", !/Theme\.signal/.test(src("modules/ScreenBezelLayer.qml")))
    ok("dock divider stripes are not signal", !/variant: "signal"; intensity/.test(src("modules/DynamicBar.qml")))
    let tiGone = true
    try { src("modules/TacticalIsland.qml"); tiGone = false } catch (e) {}
    ok("TacticalIsland.qml retired and IPC drawer() removed", tiGone && !/function drawer\(/.test(src("shell.qml")))
    ok("Bento connector is not signal", !/color: Theme\.signal/.test(src("modules/BentoControlCenter.qml")))
    ok("decor stripes exist for HazardBar", /variant === "decor"/.test(src("components/HazardBar.qml")))
}

// plain bezel: the screen frame is a plate and one rim line; no caps, vernier ticks, bevel/bridges or lip.
// Desktop decals (DecalLayer, modules/decals) are gone.
{
    const bz = src("modules/ScreenBezelLayer.qml")
    ok("bezel draws no corner caps", !/cornerCaps/.test(bz))
    ok("bezel draws no vernier ticks", !/railTicks|tickSvg/.test(bz))
    ok("bezel draws no bevel or corner bridges", !/cutoutBridges|showBevel/.test(bz))
    ok("bezel draws no machined lip", !/showLip/.test(bz))
    ok("no vernier ticks setting", !/vernierTicks/.test(src("services/state/GeometryState.qml") + framesSrc()))
    ok("no cap reach left in the bar", !/capReach/.test(src("modules/DynamicBar.qml") + src("modules/bar/BarGeometry.js")))
    let gone = true
    try { src("modules/DecalLayer.qml"); gone = false } catch (e) {}
    try { src("modules/decals/DecalText.qml"); gone = false } catch (e) {}
    ok("desktop decal layer deleted", gone)
    ok("shell no longer creates decals", !/DecalLayer/.test(src("shell.qml")))
    ok("no decals switch in SYS.CFG", !/label: "Decals"|"DECALS"|showCrosshairs|Decal scale/.test(src("modules/customizer/DecalsFxCard.qml")))
    const presets = ["glass-pills", "minimal-islands", "rounded-islands"]
    ok("presets no longer set decals", presets.every(p => !/"decals"/.test(src("presets/" + p + ".json"))))
}

// no stamps: the barcode module, stamp renderer, decals slice and preset entries are gone
{
    let gone = true
    for (const f of ["components/BarcodeStamp.qml", "modules/bar/BarcodeModule.qml"]) { try { src(f); gone = false } catch (e) {} }
    ok("stamp renderer and barcode module deleted", gone)
    ok("catalog and defaults carry no barcode", !/barcode/i.test(src("modules/bar/ModuleCatalog.js") + src("services/state/LayoutState.qml")))
    ok("ShellState has no decals slice", !/defaultDecals|decalsFile|alias decals/.test(src("services/ShellState.qml")))
    ok("SYS.CFG offers no Stamps card", !/title: "Stamps"|stampStyle|customLabel/.test(src("modules/customizer/DecalsFxCard.qml")))
    const all = readdirSync(root + "presets").filter(f => f.endsWith(".json"))
    ok("presets carry no barcode", all.every(f => !/"barcode"/.test(src("presets/" + f))))
}

// grouped windows: with the overlay drawing the focus ring, Hyprland's group border goes transparent too (one ring)
{
    const hy = src("services/Hypr.qml")
    ok("overlay ring blanks the group border as well", /border_active: "rgba\(00000000\)"[^\n]*group[^\n]*border_active/.test(hy) || /group[^\n]*border_active: "rgba\(00000000\)"/.test(hy))
    // WF-10: one clearance formula — the UI hint and the compositor reservation both use ShellState.focusOuterExtent
    ok("ShellState has focusOuterExtent", /function focusOuterExtent\(/.test(src("services/ShellState.qml")))
    ok("Hypr reserves with focusOuterExtent", /focusOuterExtent\(/.test(hy))
    ok("frame cards warn with focusOuterExtent", /focusOuterExtent\(/.test(framesSrc()))
}

// frame height (top/bottom thickness) and window spacing per axis
{
    const e = BG.frameEdges({}, 10)
    ok("height defaults to the width; spacing to the old single gap", e.height === 10 && e.gapX === 6 && e.gapY === 6, e)
    ok("legacy innerGap still applies to both axes", BG.frameEdges({ innerGap: 9 }, 10).gapX === 9 && BG.frameEdges({ innerGap: 9 }, 10).gapY === 9)
    const f = BG.frameEdges({ height: 30, innerGapX: 4, innerGapY: 14 }, 10)
    ok("own height and per-axis spacing", f.height === 30 && f.gapX === 4 && f.gapY === 14, f)
    ok("frame off: no height", BG.frameEdges({ height: 30 }, 0).height === 0)
    ok("values clamp", BG.frameEdges({ height: 999, innerGapX: -5, innerGapY: 99 }, 10).height === 48 && BG.frameEdges({ innerGapX: -5 }, 10).gapX === 0 && BG.frameEdges({ innerGapY: 99 }, 10).gapY === 32)
    ok("rim: no bar or tabs → frame height", BG.rimFor("fused", false, 32, 20) === 20 && BG.rimFor("tabs", true, 32, 20) === 20)
    ok("rim: fused bar → at least the bar", BG.rimFor("fused", true, 32, 20) === 32 && BG.rimFor("fused", true, 32, 40) === 40)
    ok("rim: floating bar → thin rim", BG.rimFor("floating", true, 32, 20) === 4)
    ok("Hypr uses per-axis spacing", /bezelEdges\.gapY/.test(src("services/Hypr.qml")) && /bezelEdges\.gapX/.test(src("services/Hypr.qml")))
    ok("SYS.CFG has height and both spacing sliders", /bezel\.height/.test(framesSrc()) && /bezel\.innerGapX/.test(framesSrc()) && /bezel\.innerGapY/.test(framesSrc()))
}

// no telemetry readouts: CPU/MEM meters, the CPU/MEM chip and SYS.STATUS are gone from the bar, catalog and defaults
{
    let gone = true
    for (const f of ["modules/bar/CpuMeterModule.qml", "modules/bar/MemMeterModule.qml", "modules/bar/CpuMemModule.qml", "modules/bar/SysStatusModule.qml"]) { try { src(f); gone = false } catch (e) {} }
    ok("telemetry modules deleted", gone)
    ok("no telemetry keys in the bar registry, catalog or default layout", !/cpumeter|memmeter|cpumem|sysstatus/.test(src("modules/DynamicBar.qml") + src("modules/SideRailBar.qml") + src("modules/CornerDock.qml") + src("modules/bar/ModuleCatalog.js") + src("services/state/LayoutState.qml") + src("services/ShellState.qml")))
    ok("dock draws no decorative stripes", !/HazardBar/.test(src("modules/DynamicBar.qml")))
}

// the lit window edge (geometry.frame.litEdge)
{
    const d = W.litEdge(defaults)
    ok("lit edge: off until chosen, bottom edge, the frame's own colour", !d.on && d.edges.join() === "bottom" && d.color === "window", d)
    ok("lit edge: missing block still complete", W.litEdge({}).glow === 6 && W.litEdge(undefined).thickness === 2)
    ok("lit edge: all = four edges, 0 px glow stays 0", (e => e.edges.length === 4 && e.glow === 0)(W.litEdge({ frame: { litEdge: { edge: "all", glow: 0 } } })))
    const none = {}, asked = W.urgentAfter(none, "urgent", "5b1c")
    ok("urgent: marked by its event, cleared by focus or closing", asked["5b1c"] === true && !W.urgentAfter(asked, "activewindowv2", "5b1c")["5b1c"] && !W.urgentAfter(asked, "closewindow", "5b1c")["5b1c"])
    ok("urgent: other events change nothing", W.urgentAfter(asked, "activewindowv2", "77aa") === asked && W.urgentAfter(none, "activewindowv2", "5b1c") === none && W.urgentAfter(asked, "movewindowv2", "5b1c,2,2") === asked)
    ok("urgent: the focused window needs no reminder", W.urgentAfter(none, "urgent", "5b1c", "0x5b1c") === none && W.urgentAfter(none, "urgent", "5b1c", "0x77aa")["5b1c"] === true)
    ok("lit edge: changing another setting keeps the lines", /model: ScriptModel \{ values: root\.cfg\.edges \}/.test(src("modules/WindowLitEdge.qml")))
    ok("urgent: event and client addresses match", W.bareAddress("0x5b1c") === W.bareAddress("5b1c"))
    const V = lib("services/state/StateValidator.js", ["checkValue"]), bad = (k, v) => V.checkValue("geometry", "frame.litEdge." + k, v) !== ""
    ok("lit edge: every default is a value the validator takes", Object.entries(defaults.frame.litEdge).every(([k, v]) => !bad(k, v)))
    ok("lit edge: absurd values refused", bad("glow", 99) && bad("thickness", 0) && bad("inset", "x") && bad("edge", "middle") && bad("color", "red") && bad("enabled", "yes"))
    ok("lit edge: a warning is striped", /mood: Qt\.vector4d\([^)]*root\.urgent \? 1 : 0/.test(src("components/LitEdge.qml")))
}

// no HUD: desktop widgets (HudFramesLayer, modules/hud) and MAX-HUD perimeter rails are gone from the shell
{
    let gone = true
    for (const f of ["modules/HudFramesLayer.qml", "modules/hud/SysDiagWidget.qml", "modules/hud/HudText.qml"]) { try { src(f); gone = false } catch (e) {} }
    ok("HUD widget layer and modules/hud deleted", gone)
    ok("shell creates no HUD layer and no perimeter mode", !/HudFramesLayer|hudPerimeter|hudGaps/.test(src("shell.qml")))
    ok("Hypr has no HUD perimeter gaps", !/hudPerimeter|hudGaps/.test(src("services/Hypr.qml")))
    ok("SYS.CFG offers no HUD widgets or MAX HUD", !/HUD widgets|MAX HUD|SCREEN-EDGE HUD|hudLayout/.test(framesSrc() + src("modules/customizer/HomeTab.qml") + src("modules/customizer/DecalsFxCard.qml")))
    ok("defaults carry no HUD frames or hud layout", !/sys_diag|hudLayout/.test(src("services/state/HudState.qml") + src("services/state/GeometryState.qml")))
    const presets = ["glass-pills", "minimal-islands", "rounded-islands"]
    ok("presets set no HUD mode, layout or widget frames", presets.every(p => { const j = JSON.parse(src("presets/" + p + ".json")); return !((j.geometry || {}).global || {}).hud && !(j.geometry || {}).hudLayout && !((j.hud || {}).frames) }))
    ok("presets carry no hud block", readdirSync(root + "presets").filter(f => f.endsWith(".json")).every(f => !("hud" in JSON.parse(src("presets/" + f)))))
}

// no coordinate readouts (W×H / XP / Y numbers) on window frames, panels or the ruler
{
    ok("no XP / Y readouts left", !/"XP "|XP -19/.test(src("modules/WindowFocusOverlay.qml") + src("modules/bar/BarRulerOverlay.qml") + src("components/HudFrame.qml")))
    ok("no Coordinates setting", !/showFrameCoords/.test(framesSrc() + src("services/state/GeometryState.qml") + src("modules/WindowFocusRules.js") + src("components/HudFrame.qml")))
    const presets = ["glass-pills", "minimal-islands", "rounded-islands"]
    ok("presets carry no coordinates switch", presets.every(p => !/showFrameCoords/.test(src("presets/" + p + ".json"))))
}

console.log(fails ? fails + " failing" : "all cases pass")
process.exit(fails ? 1 : 0)
