pragma Singleton
import QtQuick
import Quickshell
import "shadow/ShadowLook.js" as SL
import "shadow/DeskStyle.js" as DS
import "shadow/ShadowLight.js" as SLi
import "theme/Oklch.js" as Ok

// Shadows — the shadow under every app window (layout.shadows; services/Hypr.qml hands it to Hyprland) and under each desktop
// widget (its own shadow, shadowSize, shadowStrength and shadowDrop; modules/widgets/WidgetShadow.qml), and under the bars
// and pop-up panels (shadows.panels; components/PanelShadows.qml). The looks: shadow/ShadowLook.js.
Singleton {
    id: root
    readonly property var cfg: ShellState.layout.shadows || ({})
    readonly property bool windowsOn: (ShellState.hypr.decoration || {}).shadow_enabled !== false && SL.look(cfg.look) !== "off"
    readonly property real wallLuma: WallZonesService.lumaFor("global", 0.1)
    readonly property var wallTint: WallZonesService.rectTint(0, 0, 1, 1) || themeTint
    readonly property var themeTint: { const o = Ok.toOklch(Theme._prismPrimary); return { h: o.h, c: o.c / 2.2 } }
    readonly property var stillWindows: SL.resolve({ look: cfg.look === "off" ? "auto" : cfg.look, size: cfg.size, strength: cfg.strength, drop: cfg.drop }, wallLuma, wallTint)
    // Hyprland gives all windows the same shadow, so they follow the time of day but not the mouse
    readonly property var windows: SLi.forWindows(stillWindows, ShadowLight.sun, SL.dial("drop", cfg.drop))
    readonly property var hyprOptions: SL.hyprOptions(cfg, windows, (c, a) => Hypr.colorRgba(c, a))
    readonly property var ruleLua: SL.ruleLua(cfg, windowsOn)

    // a widget's: luma and tint of the wallpaper right below it; where that is next to grey, the whole wallpaper's hue
    // `w` is a widget as wanted() gives it: its own choice on top of the one for all
    function wanted(w) { return SL.together(w, cfg) }
    readonly property bool lamp: ShadowLight.follows && SL.look(cfg.look) === "auto" && !(wallLuma > SL.BRIGHT)
    function forWidget(w, luma, tint) { return w ? SL.resolve({ look: w.shadow, size: w.shadowSize, strength: w.shadowStrength, drop: w.shadowDrop }, luma, tint && tint.c > wallTint.c ? tint : wallTint, true, lamp) : null }

    // a bar's or a panel's (components/PanelShadows.qml): as the windows', and where the frost of the glass starts
    readonly property bool panelsOn: SL.look(cfg.look) !== "off" && cfg.panels !== false
    readonly property real frostFrom: panelsOn ? SL.frostFrom(["top", "bottom", "left", "right"].map(id => ShellState.barValue(id, "opacity")).concat(Object.values(ShellState.layout.moduleOverrides || {}).map(o => o?.opacity))) : SL.FROST
    readonly property var panel: panelsOn ? SL.forPanel(SLi.forWindows(SL.resolve(cfg, wallLuma, wallTint, "panel"), ShadowLight.sun, SL.dial("drop", cfg.drop) * 0.5), Hypr.blurEnabled ? frostFrom : 1) : null
    readonly property real room: panel ? Math.min(64, Math.ceil(panel.range * 0.7 + Math.max(Math.abs(panel.x), Math.abs(panel.y)))) : 0      // around a panel in a window of its own size
    property var casters: []
    function addCaster(c) { casters = casters.concat([c]) }
    function dropCaster(c) { casters = casters.filter(o => o !== c) }

    function set(key, value) { ShellState.set("layout", "shadows." + key, value) }
    function pick(look) {
        set("look", look)
        Hypr.setHyprOption("decoration.shadow_enabled", look !== "off")
    }
    // the whole desktop at once: "shadows", "boxes" or "borders" (shadow/DeskStyle.js)
    property string _picked: ""
    readonly property string style: DS.current(ShellState.lineless, WidgetLayoutService.allLists, _picked)
    function setStyle(style) {
        if (!DS.STYLES.includes(style)) return false
        _picked = style
        if (style !== "borders" && !windowsOn) pick("auto")
        set("lines", style === "borders")
        WidgetLayoutService.dressAll(list => DS.dress(list, style))
        return true
    }
    function skips(cls) { return SL.skipped(cfg).includes(cls) }
    function setApp(cls, on) { set("skip", SL.toggled(cfg, cls, on)) }
}
