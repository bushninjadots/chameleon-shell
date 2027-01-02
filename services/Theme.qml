pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "theme/Contrast.js" as Contrast
import "theme/Oklch.js" as OK
import "theme/MatugenPalette.js" as MP
import "../modules/WindowFocusRules.js" as WFR

// Theme — color tokens + type scale. Everything visual reads colors from here, never hardcoded hex.
// Source: ShellState.theme.tokens, or the Matugen output when theme.source == "matugen" (file present).
// Colour shifts (hue in degrees, saturation/contrast in -1..1) apply on top. theme.palette "oklch" (default) does them
// in OKLCH and rebuilds the Matugen chassis as even perceptual steps, sets the signal apart from the prism and keeps
// the prism hues apart, a turned hue a little quieter (theme/Oklch.js); "classic" is the HSL pipeline as it was.
Singleton {
    id: root

    // theme.mode dark | light | auto (light on bright wallpapers, dead band 0.45–0.55). wantLight = Matugen's -m; isLight also
    // needs a light palette: Matugen's "light" set or lightTokens (a look that locks its own palette stays dark)
    readonly property string modePref: (ShellState.theme || {}).mode || "dark"
    property bool _autoLight: false; onBgLumaChanged: _autoLight = bgLuma > 0.55 || (_autoLight && bgLuma > 0.45)
    readonly property bool wantLight: modePref === "light" || (modePref === "auto" && _autoLight)
    readonly property bool canLight: ShellState.theme.source === "matugen" ? !!(mat && mat.light) : !ShellState.theme.lockPalette && !!ShellState.theme.lightTokens
    readonly property bool deskLight: wantLight && canLight      // the desktop's own: what other programs, the wallpaper and the lock follow
    // a window the shell matches (WindowMatch): { light, alpha, colours: the twelve of _target }. Only what is shown changes, never the tokens below
    property var look: null
    readonly property bool isLight: look ? look.light : deskLight
    readonly property var t: (deskLight && ShellState.theme.source !== "matugen" && ShellState.theme.lightTokens) || ShellState.theme.tokens || {}
    readonly property var hsl: ShellState.theme.hsl || {}
    readonly property var mat: matugenData
    function pick(name) {
        if (ShellState.theme.source === "matugen" && mat) {
            const m = deskLight && mat.light ? mat.light : mat
            if (m[name]) return m[name]
            if (m.colors && m.colors[name]) return m.colors[name]
        }
        return t[name]
    }
    function shift(c, isAccent) {
        const h = hsl.hue || 0, s = hsl.saturation || 0, k = hsl.contrast || 0
        if (!h && !s && !k) return c
        let hue = c.hslHue < 0 ? 0 : c.hslHue, sat = c.hslSaturation, lig = c.hslLightness
        if (isAccent) { hue = ((hue * 360 + h) % 360 + 360) % 360 / 360; sat = Math.max(0, Math.min(1, sat * (1 + s))) }
        lig = Math.max(0, Math.min(1, 0.5 + (lig - 0.5) * (1 + k)))
        return Qt.hsla(hue, sat, lig, c.a)
    }
    readonly property bool okPalette: (ShellState.theme || {}).palette !== "classic"
    readonly property bool fromMatugen: ShellState.theme.source === "matugen" && !!mat
    function q(o) { return Qt.rgba(o.r, o.g, o.b, o.a === undefined ? 1 : o.a) }   // Oklch.js { r, g, b, a } → color
    function tok(name, accent) {
        const c = Qt.color(pick(name) || "#FF00FF")
        return okPalette ? q(OK.shift(c, hsl, accent === true)) : shift(c, accent === true)
    }
    readonly property var _rawRamp: okPalette && fromMatugen ? OK.ladder(Qt.color(pick("chassisBase") || "#111214"), deskLight, hsl) : null
    function rung(i, name) { return _plan.ramp ? q(_plan.ramp[i]) : tok(name) }
    readonly property var _rawAcc: okPalette ? OK.accents({
        seed: fromMatugen && mat.wallpaperSeed && ["scheme-fidelity", "scheme-content"].includes(ShellState.theme.matugenScheme)
              ? Qt.color(mat.wallpaperSeed) : null, hint: fromMatugen && mat.wallpaperSeed && !/monochrome|neutral/.test(ShellState.theme.matugenScheme) ? Qt.color(mat.wallpaperSeed) : null,
        adjustments: hsl, signal: tok("accentSignal", true),
        primary: pick("prismPrimary") ? tok("prismPrimary", true) : null,
        secondary: pick("prismSecondary") ? tok("prismSecondary", true) : null,
        tertiary: pick("prismTertiary") ? tok("prismTertiary", true) : null }, deskLight) : null
    readonly property string colorStyle: _rawRamp ? ShellState.theme.colorStyle || "original" : "original"
    function stylePlan(name) { return OK.styled(name, _rawRamp, _rawAcc, deskLight) }
    readonly property var _plan: stylePlan(colorStyle)
    readonly property var _acc: _plan.accents
    readonly property color _base: rung(0, "chassisBase")
    readonly property color _surface: rung(1, "chassisSurface")
    readonly property color _elevated: rung(2, "chassisElevated")
    readonly property color _hairline: tok("strokeHairline")
    // text — chameleon-4ss (3): a contrast floor keeps every text and accent role >= 4.5:1 on base, surface AND elevated,
    // whatever Matugen or a preset writes (nudged toward white / black, hue kept); accents are readable as text too
    readonly property var chassis: [_base, _surface, _elevated]   // the targets: floors never read a mid-glide colour
    readonly property real _least: deskLight ? 5.1 : 4.5      // light panels let some of a dark wallpaper through: grey words start with room to lose
    function _floor(c, on, t) { const f = Contrast.floorColor(c, on, t || 4.5); return Qt.rgba(f.r, f.g, f.b, c.a) }
    function contrastFloor(c) { return _floor(c, look ? look.colours.slice(0, 3) : chassis) } function onTint(c, a) { return q(Contrast.tintInk(c, a, [base, surface, elevated], _least + 0.3)) }   // onTint: c as words on a veil of itself
    readonly property color _text: _floor(tok("textPrimary"), chassis)
    readonly property real secondaryAlpha: look ? look.alpha : Contrast.floorAlpha(_text, 0.65, chassis, _least)
    readonly property color _muted: _floor(tok("textMuted"), chassis, _least)
    // accents — semantic, never swap: signal = focus/selection, nominal = healthy/ON, warning = faults (+stripes +[!])
    readonly property color _signal: _acc ? q(Contrast.floorColor(_acc.signal, chassis, 4.5)) : _floor(tok("accentSignal", true), chassis)   // >= 4.5:1 on every chassis
    // signal stays for focus and selection only. To bring the vermilion decoration back, set this to `signal`.
    readonly property color decor: textSecondary
    // oklch: nominal / warning stay in their meaning's hue band (chartreuse→mint / amber) but step away from the signal
    readonly property var _sem: okPalette ? OK.semantics({ signal: _signal, nominal: tok("accentNominal", true), warning: tok("accentWarning") }) : null
    readonly property color _nominal: _floor(_sem && _sem.nominal ? q(_sem.nominal) : tok("accentNominal", true), chassis)
    readonly property color _warning: _floor(_sem && _sem.warning ? q(_sem.warning) : tok("accentWarning"), chassis)   // never hue-shifted by the sliders: warnings stay amber
    // Prismatic rim (design/master-spec.md §2.2): Matugen primary → tertiary → secondary. Decorative only.
    readonly property color _prismPrimary: _acc && _acc.primary ? q(_acc.primary) : pick("prismPrimary") ? tok("prismPrimary", true) : _signal
    readonly property color _prismTertiary: !pick("prismTertiary") ? _nominal : _acc && _acc.tertiary ? q(_acc.tertiary) : tok("prismTertiary", true)
    readonly property color _prismSecondary: !pick("prismSecondary") ? _muted : _acc && _acc.secondary ? q(_acc.secondary) : tok("prismSecondary", true)   // (the Matugen file can land between bindings)
    // Glide: the tokens the shell draws follow the targets above through OKLab over ~0.5 s (wallpaper, preset, slider
    // changes); one tween for all of them. Reduced motion and the load-time jump (animMs 0) snap.
    readonly property var _target: look ? look.colours : [_base, _surface, _elevated, _hairline, _text, _muted, _signal, _nominal, _warning,
                                    _prismPrimary, _prismTertiary, _prismSecondary]
    property var _to: _target   // a binding until the first glide replaces it; _out never reads _target (binding loop)
    property var _from: []
    property real _g: 1
    on_TargetChanged: {
        const nt = _target, was = _to || []
        if (was.length === nt.length && nt.every((c, i) => Qt.colorEqual(c, was[i]))) return
        if (animMs(520) <= 0 || was.length !== nt.length) { glideAnim.stop(); _to = nt; _g = 1; return }
        const g = _g, fr = _from
        _from = g >= 1 ? was : was.map((c, i) => q(OK.mix(fr[i], c, g)))   // where the glide is now
        _to = nt
        glideAnim.restart()
    }
    readonly property var _out: _g >= 1 ? _to : _to.map((c, i) => q(OK.mix(_from[i], c, _g)))
    // the shown colours are written, not bound: bound to _out they warn "undefined to QColor" while the engine tears down
    readonly property var _shownNames: ["base", "surface", "elevated", "hairline", "text", "muted", "signal", "nominal", "warning",
                                        "prismPrimary", "prismTertiary", "prismSecondary"]
    on_OutChanged: { const o = _out; if (o && o.length === _shownNames.length) _shownNames.forEach((n, i) => root[n] = o[i]) }
    NumberAnimation { id: glideAnim; target: root; property: "_g"; from: 0; to: 1; duration: root.animMs(520); easing.type: Easing.InOutCubic }
    property color base: _base; property color surface: _surface
    property color elevated: _elevated
    property color hairline: _hairline
    property color text: _text
    readonly property color outline: ShellState.lineless ? "transparent" : hairline       // the resting outline of cards, fields and buttons; focus and state lines are drawn anyway
    readonly property color barOutline: ShellState.barLineless ? "transparent" : hairline       // the same on a bar, and in a widget: each has its own switch
    readonly property color widgetOutline: ShellState.widgetLineless ? "transparent" : hairline
    function outlineOf(c, alpha, off) { return off ?? ShellState.lineless ? "transparent" : Qt.rgba(c.r, c.g, c.b, alpha) }
    readonly property color textSecondary: Qt.rgba(text.r, text.g, text.b, secondaryAlpha)
    property color muted: _muted
    property color signal: _signal; readonly property color signalInk: onTint(signal, 0.18)   // the accent as words: the same colour, unless that is too faint on its own tint
    property color nominal: _nominal; readonly property color warningInk: onTint(warning, 0.18)
    property color warning: _warning
    property color prismPrimary: _prismPrimary
    // chassis outlines follow the wallpaper (Matugen prism): rim = accent/glow border ink, rimLine = the plain hairline outline
    readonly property color rim: prismPrimary
    readonly property color rimLine: Qt.rgba(prismPrimary.r, prismPrimary.g, prismPrimary.b, 0.45)
    readonly property color windowLine: { const l = WFR.line(ShellState.geometry), c = namedColor(l.role, rim); return Qt.rgba(c.r, c.g, c.b, c.a * l.alpha) }   // the focused window's line
    property color prismTertiary: _prismTertiary
    property color prismSecondary: _prismSecondary
    // glass sheen: white highlight laid over "glass" fills by AdaptiveContainer, top of the body → fade-out edge
    readonly property color glassSheenPeak: isLight ? Qt.rgba(text.r, text.g, text.b, 0.06) : Qt.rgba(1, 1, 1, 0.15)   // white vanishes on light glass
    readonly property color glassSheenTop: isLight ? Qt.rgba(text.r, text.g, text.b, 0.04) : Qt.rgba(1, 1, 1, 0.09)
    readonly property color glassSheenMid: isLight ? Qt.rgba(text.r, text.g, text.b, 0.015) : Qt.rgba(1, 1, 1, 0.025)
    readonly property color glassSheenEdge: Qt.rgba(1, 1, 1, 0)
    // named token resolver for per-panel & per-module overrides
    function namedColor(name, fallback) {
        if (!name || name === "inherit" || name === "auto") return fallback
        if (name === "signal") return signal
        if (name === "nominal") return nominal
        if (name === "warning") return warning
        if (name === "text" || name === "primary") return text
        if (name === "secondary") return textSecondary
        if (name === "muted") return muted
        if (name === "decor") return decor
        if (name === "prism" || name === "rim") return rim
        if (name === "base") return base
        if (name === "surface") return surface
        if (name === "elevated") return elevated
        if (name === "hairline") return hairline
        if (name === "rimLine" || name === "window") return name === "window" ? windowLine : rimLine
        if (typeof name === "string" && name.charAt(0) === "#") return Qt.color(name)
        return fallback
    }

    // Background-adaptive panel readability tokens ("auto" | "scrim" | "dark" | "light")
    //   auto:  a base-colour scrim when the wallpaper nears the text's lightness (inkLuma > 0.28; dark ones in light mode)
    //   scrim: always backs panels/transparent frames with a dark scrim
    //   dark / light: dark ink (_dk) on bright wallpapers / Theme.text on dark ones, no scrim
    readonly property string hudContrast: (ShellState.theme || {}).hudContrast || "auto"
    readonly property real bgLuma: WallpaperService.bgLuminance
    readonly property bool darkInk: hudContrast === "dark"
    readonly property real inkLuma: isLight ? 1 - bgLuma : bgLuma
    readonly property color _dk: isLight ? text : base   // the dark ink: the text colour in light mode
    readonly property real hudScrimAlpha: hudContrast === "scrim" ? 0.70
                                        : hudContrast === "auto" ? Math.max(0, Math.min(0.68, (inkLuma - 0.28) * 1.45))
                                        : 0.0
    readonly property color hudScrim: Qt.rgba(base.r, base.g, base.b, hudScrimAlpha)
    readonly property color scrim: isLight ? Qt.rgba(text.r, text.g, text.b, 0.32) : Qt.rgba(base.r, base.g, base.b, 0.6)   // fixed dim behind a selection or modal (never background-adaptive)
    // legibility floor for translucent fills that carry text (glass, wireframe islands): same ramp as the HUD scrim,
    // so 0 on dark wallpapers (fills unchanged) and ~0.72 on near-white ones, keeping bar text >= 4.5:1
    readonly property real glassFloor: isLight ? Math.min(0.92, hudScrimAlpha * 1.3) : Math.min(0.85, hudScrimAlpha * 1.06)   // light glass over dark walls needs more
    function zoneLuma(zone) { return WallZonesService.lumaFor(zone, bgLuma) }
    function zoneInkLuma(zone) { const l = zoneLuma(zone); return isLight ? 1 - l : l }
    function zoneScrimAlpha(zone) { return Contrast.zoneScrimAlpha(hudContrast, zoneInkLuma(zone)) }
    function zoneGlassFloor(zone) { return Contrast.zoneGlassFloor(hudContrast, zoneInkLuma(zone)) }
    readonly property color hudMuted: darkInk ? Qt.rgba(_dk.r, _dk.g, _dk.b, 0.65)
                                    : hudScrimAlpha > 0.2 ? Qt.rgba(text.r, text.g, text.b, 0.68)
                                    : muted
    readonly property color hudHairline: darkInk ? Qt.rgba(_dk.r, _dk.g, _dk.b, 0.35)
                                       : hudScrimAlpha > 0.2 ? Qt.rgba(text.r, text.g, text.b, 0.30)
                                       : hairline

    // panel fill for a fill mode + opacity
    function fill(mode, opacity, fillInk) {
        if (mode === "none") return "transparent"
        const b = fillInk || base
        const a = mode === "glass" ? Math.max(Math.min(opacity, 0.85), glassFloor) : opacity
        return Qt.rgba(b.r, b.g, b.b, a)
    }
    // popup fill: keep glass legibility floor and accent tinting aligned with AdaptiveContainer/ScreenBezelLayer
    function popupFill(mode, opacity, fillInk, accentInk) {
        if (mode === "none") return "transparent"
        const m = mode
        const baseInk = fillInk || base
        const accInk = accentInk || decor
        if (m === "tinted") return Qt.rgba(baseInk.r * 0.86 + accInk.r * 0.14, baseInk.g * 0.86 + accInk.g * 0.14, baseInk.b * 0.86 + accInk.b * 0.14, opacity)
        if (m === "glass") return Qt.rgba(baseInk.r, baseInk.g, baseInk.b, Math.max(Math.min(opacity, 0.78), glassFloor))
        return Qt.rgba(baseInk.r, baseInk.g, baseInk.b, opacity)
    }

    // Popout outline matched to the chassis it grows from: the bar's border mode, colour and thickness exactly as
    // AdaptiveContainer draws them (lineColor / strokeWidth), or the frame's rim (ScreenBezelLayer) when the bar is fused
    // into the bezel. { on, color, width, dashed, halo }
    function barPopoutStroke(bar, host) {
        const barId = bar ? bar.barId : "top"
        const finish = bar && bar.bezelMerged ? ShellState.bezelFinish : null
        const prop = key => (host && host.moduleKey) ? ShellState.resolve(barId, host.moduleKey, key) : ShellState.barValue(barId, key)
        const dock = Boolean(bar && bar.isBottom && bar.barMode === "dock")
        const mode = finish ? finish.border : (prop("border") || (dock ? "double-bevel" : "hairline"))
        const size = finish ? Number(finish.borderWidth) : Number(prop("borderSize") ?? 1)
        if (ShellState.barLineless || mode === "none" || !(size > 0)) return { on: false, mode: "none", color: "transparent", width: 0, dashed: false, doubleBevel: false, innerColor: "transparent", halo: "transparent", halo2: "transparent", bleed: 2 }
        const accentInk = namedColor(finish ? finish.accent : prop("accent"), rim)
        const colorName = finish ? finish.borderColor : prop("borderColor")
        const color = colorName ? namedColor(colorName, finish ? hairline : accentInk)
            : (mode === "accent" || mode === "glow") ? accentInk : rimLine
        return { on: true, mode: mode, color: color, width: size, dashed: mode === "dashed",
                 doubleBevel: mode === "double-bevel", innerColor: Qt.rgba(color.r, color.g, color.b, 0.68),
                 halo: mode === "glow" ? Qt.rgba(color.r, color.g, color.b, finish ? 0.18 : 0.22) : "transparent",   // +3px: the bezel's / bar's inner glow
                 halo2: mode === "glow" && !finish ? Qt.rgba(color.r, color.g, color.b, 0.10) : "transparent",   // +7px: the bar's outer glow (AdaptiveContainer)
                 // window room past the outline for the widest stroke drawn: +7 outer glow, +3 inner glow / double-bevel, line
                 bleed: Math.max(2, Math.ceil((size + (mode === "glow" && !finish ? 7 : (mode === "glow" || mode === "double-bevel") ? 3 : 0)) / 2) + 1) }
    }

    // Popout fill color (plus vertical gradient stops for "gradient" mode) matched to the host bar at edgeY
    function barPopoutFill(bar, edgeY, host) {
        const id = bar ? bar.barId : "top"
        const key = host?.moduleKey || ""
        const cfg = ShellState.bar(id)
        const ov = (ShellState.layout.moduleOverrides || {})[key] || {}
        const choice = ov.popoutFill || cfg.popoutFill || "bar"
        const custom = choice !== "bar"
        const finish = bar?.bezelMerged ? ShellState.bezelFinish : null
        const prop = k => key && ov.popoutFill !== "bar" ? ShellState.resolve(id, key, k) : ShellState.barValue(id, k)
        const chassis = bar?.chassis
        const group = ov.popoutFill !== "bar" && !ov.split && (!ov.attach || ov.attach === "inherit") && cfg.islandFills?.[key.split(".")[1]]
        const mode = custom ? choice : finish ? finish.fill || "solid" : chassis?.fillMode || group || prop("fill") || "solid"   // a bar in the frame has no fill of its own: the frame's
        const op = Number(finish?.opacity ?? prop("opacity") ?? 0.92)
        const ink = finish ? namedColor(finish.fillColor, base) : base
        const mix = (a, b, t, alpha) => Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, alpha)
        const spec = (start, end) => ({ mode, custom, origin: bar?.windowOrigin, gradient: !!end, start, end: end || start,
            liquid: ShellState.theme.glassOptics === "liquid" && (mode === "glass" || mode === "tinted") })
        if (!custom && !finish && chassis && mode !== "gradient" && mode !== "none") return spec(chassis.fillColor)
        if (mode === "none") return spec(mix(ink, ink, 0, Math.max(0.5, glassFloor)))
        if (mode === "glass") return spec(finish ? fill("glass", op, ink) : popupFill("glass", op, ink))
        if (mode === "tinted") return spec(mix(ink, custom ? rim : namedColor(finish?.accent || prop("accent"), decor), 0.14, op))
        if (mode === "gradient") {
            const dark = mix(ink, ink, 0, op)
            if (custom) return spec(dark, mix(elevated, rim, 0.09, op))
            if (finish) {
                const t = Math.max(0, Math.min(1, Number(edgeY) / Math.max(1, bar.screen?.height || 1080)))
                return spec(mix(surface, ink, t, op), bar.isBottom ? mix(ink, surface, 0.55, op) : dark)
            }
            return bar?.isBottom ? spec(mix(surface, ink, 0, op), dark) : spec(dark)
        }
        return spec(mix(ink, ink, 0, custom ? 1 : op))
    }

    // type
    readonly property var fonts: ShellState.theme.fonts || {}
    readonly property string font: root.fonts.ui || "JetBrains Mono"
    readonly property string fontDisplay: root.fonts.display || root.font     // big clocks / headings in themed skins
    readonly property string fontMono: root.fonts.mono || "JetBrains Mono"   // readouts
    readonly property var fontFeatures: ({ "tnum": 1, "calt": root.fonts.ui === "DotMatrix Code" ? 1 : 0 })
    readonly property bool dotMatrix: root.fonts.ui === "DotMatrix Mono" || root.fonts.ui === "DotMatrix Code"
    readonly property real textScale: ({ large: 1.15, larger: 1.3 })[ShellState.layout.textSize] || 1   // THEME › COLOURS & TEXT › Text size
    readonly property int sizeXs: Math.round(9 * textScale); readonly property int sizeSm: Math.round(10 * textScale)
    readonly property int sizeMd: Math.round((dotMatrix ? 12 : 11) * textScale); readonly property int sizeLg: Math.round((dotMatrix ? 13 : 12) * textScale)
    readonly property int sizeXl: Math.round((dotMatrix ? 19 : 18) * textScale); readonly property int sizeHero: Math.round((dotMatrix ? 27 : 26) * textScale)      // the clock of a bar's middle and of a corner piece
    readonly property int sizeRead: Math.round(11 * textScale); readonly property int sizeText: Math.round(12 * textScale); readonly property int sizeTitle: Math.round(15 * textScale)   // read at arm's length, not from the bar; Text and Title: Settings and the panels

    // corner(px): a corner drawn as px at the reference shell radius (8), scaled to the look's own: square looks (radius 0 or
    // a chamfer) give 0, rounder ones up to 1.5x, never past an island's 14. Circles, pills and tracks keep a plain radius.
    readonly property var _geo: (ShellState.geometry || {}).global || {}
    readonly property bool chamfered: Number(_geo.chamferSize) > 0
    readonly property real cornerScale: chamfered ? 0 : Math.max(0, Math.min(12, Number(_geo.cornerRadius ?? 8) || 0)) / 8
    function corner(px) { return Math.min(14, Math.round(px * cornerScale)) }

    // Matugen output (optional). Expected keys match the token names above.
    property var matugenData: null
    property string matugenError: ""
    function acceptMatugen(raw) {
        const r = MP.clean(raw, Object.keys(ShellState.theme.tokens || {}).concat(["wallpaperSeed", "prismPrimary", "prismSecondary", "prismTertiary"]))
        if (r.data) { matugenData = r.data; matugenError = "" } else matugenError = r.error
        _matTried = true
    }
    FileView {
        id: palette; path: (ShellState.theme.matugenPath || "").replace(/^~/, Quickshell.env("HOME"))
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: root.acceptMatugen(text())
        onLoadFailed: { root.matugenError = qsTr("Palette file unavailable"); root._matTried = true; if (path) folder.running = !folder.made }
    }
    // a file in a folder that is not there yet cannot be watched: on a new install the first wallpaper would change nothing
    Process { id: folder; property bool made: false; command: ["mkdir", "-p", "--", String(palette.path).replace(/\/[^\/]*$/, "")]; onExited: { made = true; palette.reload() } }

    readonly property bool reducedMotion: ContextProfile.lowMotion || Boolean((ShellState.theme || {}).reducedMotion)
    // WS3 V6: 0 until ShellState has loaded — the first ~0.4 s (defaults → saved theme / Matugen colours) is a state
    // jump, not motion, and reduced motion is not known before theme.json is read
    // settled: theme.json applied and the first Matugen read done (set after the data lands: the jump itself takes 0 ms)
    property bool _matTried: false
    readonly property bool settled: ShellState.themeLoaded
        && (ShellState.theme.source !== "matugen" || !ShellState.theme.matugenPath || _matTried)
    function animMs(ms) { return reducedMotion || !settled ? 0 : Math.round(ms * motionPreset.speed) }
    // How surfaces move. style: how one grows out of the bar (slide / fade / pop / zoom; BarPopoutStage, BarPopoutSeam and
    // Bento read it). pace: multiplies every duration, so above 1 is slower. enter / move: Bezier curves for something
    // that arrives, and for something that travels. spring: the spring components/Spring.js runs, where it isn't the style's.
    // The curves are common ones: Material 3's (m3, fade), iOS's (fluid), "back", which shoots past and returns (pop).
    function _motion(style, pace, enter, move, spring) {
        const curve = c => c.concat([1, 1])
        return { style: style, speed: pace, decel: curve(enter), emphasized: curve(move || enter), spring: spring }
    }
    readonly property var motionPresets: ({
        m3: _motion("slide", 1, [0.05, 0.7, 0.1, 1], [0.05, 0, 0.133, 0.06, 0.167, 0.4, 0.208, 0.82, 0.25, 1]),
        snappy: _motion("slide", 0.65, [0.2, 0.9, 0.3, 1]),
        fluid: _motion("slide", 1.1, [0.32, 0.72, 0, 1]),
        bouncy: _motion("slide", 1.3, [0.3, 1.55, 0.55, 1], [0.3, 1.45, 0.55, 1], "bouncy"),
        smooth: _motion("slide", 1.4, [0.45, 0, 0.2, 1], [0.6, 0, 0.3, 1]),
        fade: _motion("fade", 0.9, [0.2, 0, 0, 1]),
        pop: _motion("pop", 1, [0.34, 1.56, 0.64, 1], [0.34, 1.3, 0.64, 1]),
        zoom: _motion("zoom", 1, [0.05, 0.7, 0.1, 1])
    })
    readonly property string motionName: (ShellState.theme || {}).motion || "m3"
    readonly property var motionPreset: motionPresets[motionName] || motionPresets.m3
    readonly property real motionSpeed: (reducedMotion || !settled) ? 0 : motionPreset.speed
    readonly property string motionStyle: motionPreset.style || "slide"
    readonly property string motionSpring: motionPreset.spring || motionStyle
    readonly property var emphasizedDecel: motionPreset.decel
    readonly property var emphasized: motionPreset.emphasized
    // how long things take (DESIGN.md, Motion): tap a press · quick a colour, a hover · move a row, a marker · panel · slow · scene a large change
    readonly property int animTap: animMs(100); readonly property int animQuick: animMs(140); readonly property int animMove: animMs(180)
    readonly property int animPanel: animMs(220); readonly property int animSlow: animMs(320); readonly property int animScene: animMs(420)
    // surfaces that grow out of the bar (close ≈ 0.7× open, ease-in), and hover intent (Herdr; the stage has PopoutIntent.graceMs)
    readonly property int surfaceOpenMs: animMs(220); readonly property int surfaceCloseMs: animMs(160)
    readonly property int hoverOpenMs: 120
    readonly property int hoverCloseMs: 280
    // revealOpacity / revealScale: keep identical to modules/island/BarPopoutMath.js revealOpacity / revealScale (the
    // stage and Bento use that copy with an explicit style; tools/bar-popouts-check.mjs checks it)
    function revealOpacity(p) { return reducedMotion || motionStyle === "slide" ? 1 : Math.max(0, Math.min(1, p * 1.4)) }
    function revealScale(p) {
        if (reducedMotion) return 1
        if (motionStyle === "pop") return 0.6 + 0.4 * p
        if (motionStyle === "zoom") return 1.1 - 0.1 * Math.min(1, p)
        return 1
    }
    readonly property var hueColors: ["#ff0000", "#ffff00", "#00ff00", "#00ffff", "#0000ff", "#ff00ff", "#ff0000"]; readonly property var helixInks: ["#4fc0b4", "#3d8fd0", "#8a6fc4", "#c4506e", "#74b489", "#ffc39a", "#ff5238"]   // Inkhelix: round the helix, the near side, the thread
}
