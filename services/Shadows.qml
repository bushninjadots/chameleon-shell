pragma Singleton
import QtQuick
import Quickshell
import "shadow/ShadowLook.js" as SL
import "shadow/DeskStyle.js" as DS
import "shadow/ShadowLight.js" as SLi
import "theme/Oklch.js" as Ok

// Shadows — the shadow under every app window (layout.shadows; services/Hypr.qml hands it to Hyprland) and under each desktop
// widget (its own shadow, shadowSize, shadowStrength and shadowDrop; modules/widgets/WidgetShadows.qml), and under the bars
// and pop-up panels (components/PanelShadows.qml). Each part can have its own (shadows.parts). The looks: shadow/ShadowLook.js.
Singleton {
    id: root
    readonly property var cfg: ShellState.layout.shadows || ({})
    // one of SL.PARTS: its own choice (shadows.parts) on top of the one for all
    readonly property var parts: { const o = {}; for (const id of SL.PARTS) o[id] = SL.forPart(cfg, id); return o }
    readonly property bool windowsOn: (ShellState.hypr.decoration || {}).shadow_enabled !== false && parts.windows.look !== "off"
    readonly property real wallLuma: WallZonesService.lumaFor("global", 0.1)
    readonly property var wallTint: WallZonesService.rectTint(0, 0, 1, 1) || themeTint
    readonly property var themeTint: { const o = Ok.toOklch(Theme._prismPrimary); return { h: o.h, c: o.c / 2.2 } }
    readonly property var stillWindows: SL.resolve(Object.assign({}, parts.windows, parts.windows.look === "off" ? { look: "auto" } : {}), wallLuma, wallTint)
    // Hyprland gives all windows the same shadow, so they follow the time of day but not the mouse
    readonly property var windows: SLi.forWindows(stillWindows, ShadowLight.sun, SL.dial("drop", parts.windows.drop))
    readonly property var hyprOptions: SL.hyprOptions(cfg, windows, (c, a) => Hypr.colorRgba(c, a))
    readonly property var ruleLua: SL.ruleLua(cfg, windowsOn)

    // a widget's: luma and tint of the wallpaper right below it; where that is next to grey, the whole wallpaper's hue
    // `w` is a widget as wanted() gives it: its own choice on top of its part's. words: it has no panel, its letters cast the shadow
    function wanted(w, words) { return SL.together(w, words ? parts.words : parts.widgets) }
    readonly property bool lamp: ShadowLight.follows && parts.widgets.look === "auto" && !(wallLuma > SL.BRIGHT)
    function forWidget(w, luma, tint) { return w ? SL.resolve({ look: w.shadow, size: w.shadowSize, strength: w.shadowStrength, drop: w.shadowDrop, side: w.shadowSide }, luma, tint && tint.c > wallTint.c ? tint : wallTint, true, lamp) : null }

    // a bar's or a panel's (components/PanelShadows.qml), by part: as the windows', and where the frost of the glass starts
    readonly property bool panelsOn: SL.PANELS.some(id => parts[id].look !== "off")
    readonly property real frostFrom: panelsOn ? SL.frostFrom(["top", "bottom", "left", "right"].map(id => ShellState.barValue(id, "opacity")).concat(Object.values(ShellState.layout.moduleOverrides || {}).map(o => o?.opacity))) : SL.FROST
    readonly property var panels: {
        const out = {}
        for (const id of SL.PANELS) out[id] = SL.forPanel(SLi.forWindows(SL.resolve(parts[id], wallLuma, wallTint, "panel"), ShadowLight.sun, SL.dial("drop", parts[id].drop) * 0.5), Hypr.blurEnabled ? frostFrom : 1)
        return out
    }
    readonly property real room: {      // around a panel in a window of its own size
        let most = 0
        for (const s of Object.values(panels)) if (s) most = Math.max(most, Math.ceil(s.range * 0.7 + Math.max(Math.abs(s.x), Math.abs(s.y))))
        return Math.min(64, most)
    }
    property var casters: []
    function addCaster(c) { if (casters.indexOf(c) === -1) casters = casters.concat([c]) }
    function dropCaster(c) { casters = casters.filter(o => o !== c) }

    function set(key, value) { ShellState.set("layout", "shadows." + key, value) }
    // Hyprland has a switch of its own for the windows' shadow: it follows
    function _sync() { Hypr.setHyprOption("decoration.shadow_enabled", SL.forPart(cfg, "windows").look !== "off") }
    function pick(look) { set("look", look); _sync() }
    // one part's own look or slider (id "": the one for all); undefined gives it back to the one for all
    function own(id) { return id ? (cfg.parts || {})[id] || {} : cfg }
    function setPart(id, key, value) {
        if (id && !SL.PARTS.includes(id)) return
        set(id ? "parts." + id + "." + key : key, value)
        if (key === "look") _sync()
    }
    function clearPart(id) { set("parts." + id, undefined); _sync() }
    // the whole desktop at once: "shadows", "boxes" or "borders" (shadow/DeskStyle.js)
    property string _picked: ""
    readonly property string style: DS.mixed(cfg) ? "mix" : DS.current(ShellState.lineless, WidgetLayoutService.allLists, _picked)
    function setStyle(style) {
        if (!DS.STYLES.includes(style)) return false
        _picked = style; _boxed = false
        if (style !== "borders" && !windowsOn) pick("auto")
        _setEdges({ lines: style === "borders", edges: {} })
        WidgetLayoutService.dressAll(list => DS.dress(list, style))
        return true
    }
    // borders around one part ("bar", "frame", "windows", "widgets", "panels") or "" for all of them
    property bool _boxed: false
    readonly property var lined: ({ bar: !ShellState.barLineless, frame: !ShellState.frameLineless, windows: !ShellState.windowLineless, widgets: !ShellState.widgetLineless, panels: !ShellState.lineless })
    function _setEdges(change) { ShellState.set("layout", "shadows", Object.assign({}, cfg, change)) }
    function setLines(part, on) {
        if (part && !DS.EDGES.includes(part)) return false
        _setEdges(part ? DS.edged(cfg, part, on) : { lines: on, edges: {} })
        if (part !== "widgets") return true
        // a border needs a box to go around: widgets without one get theirs, and lose it again with the border
        const lists = WidgetLayoutService.allLists
        if (on && DS.current(true, lists, "boxes") === "shadows") { _boxed = true; WidgetLayoutService.dressAll(list => DS.dress(list, "boxes")) }
        else if (!on && _boxed) { _boxed = false; WidgetLayoutService.dressAll(list => DS.dress(list, "shadows")) }
        return true
    }
    function skips(cls) { return SL.skipped(cfg).includes(cls) }
    function setApp(cls, on) { set("skip", SL.toggled(cfg, cls, on)) }
}
