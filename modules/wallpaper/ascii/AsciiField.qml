pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// AsciiField — the "ascii" procedural wallpaper: character-cell looks drawn fully on the GPU in two passes. ascii-field.frag
// runs once per cell (an item cols x rows px, kept as a texture) and decides each cell's ink, glyph and colour; then
// ascii-glyph.frag stamps the glyphs from an atlas of Text items (Theme.fontMono, white, 16 cells a row) over Theme.base.
// Looks are ported from ascii.rest by bas3line (https://github.com/bas3line/ascii, MIT; LICENSE-ascii-rest) and
// ASCIIGround by Eoic (https://github.com/Eoic/ASCIIGround, MIT; LICENSE-asciiground), plus a few written here; see
// ProceduralCatalog.ASCII_LOOKS. The host (ProceduralWallpaperContent) owns time, the pointer lens and the ripple; a
// frame costs one uniform write. The software scene graph has no ShaderEffect: status reports Error and the host shows
// Theme.base.
Item {
    id: view

    property var config: null           // ProceduralCatalog ascii block
    property real time: 0               // seconds of look time
    property vector4d lens: Qt.vector4d(0.5, 0.5, 0, 0)    // pointer x, y (0..1), strength
    property vector4d pulse: Qt.vector4d(0, 0, 0, 0)       // ripple front 0..1, strength

    readonly property bool gpu: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool dark: Theme.base.hslLightness < 0.5
    readonly property int status: !view.gpu ? ShaderEffect.Error : fx.item ? fx.item.status : ShaderEffect.Uncompiled
    readonly property string log: fx.item ? fx.item.log : ""

    // the cell: the chosen type-scale step, a little larger, at the mono font's advance and line height
    readonly property int px: {
        const s = view.config ? view.config.cellSize : "md"
        return Math.round((s === "sm" ? Theme.sizeRead : s === "lg" ? Theme.sizeLg : s === "xl" ? Theme.sizeXl : Theme.sizeMd) * 1.3)
    }
    FontMetrics {
        id: fm
        font.family: Theme.fontMono
        font.pixelSize: view.px
    }
    readonly property int cw: Math.max(4, Math.ceil(fm.advanceWidth("M")))
    readonly property int ch: Math.max(6, Math.ceil(fm.height))
    readonly property int cols: Math.max(1, Math.ceil(view.width / view.cw))
    readonly property int rows: Math.max(1, Math.ceil(view.height / view.ch))

    // atlas cells: 0..15 the ramp (blank first), 16..31 SPECIAL, 32..63 KANA; ascii-field.frag's G_* codes match
    readonly property string special: "|/\\-.·+*✦~',:o=^"
    readonly property string kana: "ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆ0123456789"
    readonly property var ramp: Array.from(view.config ? view.config.ramp : " .:-=+*#%@").slice(0, 16)
    readonly property var glyphs: {
        const r = view.ramp.slice()
        while (r.length < 16) r.push(" ")
        return r.concat(Array.from(view.special), Array.from(view.kana))
    }

    // colour stops at the theme's lightness: light glyphs on a dark base, dark glyphs on a light one. Dark ink on a light
    // base reads weaker than light on dark (thin strokes, low contrast at the faint end), so the light stops sit deeper
    // and more saturated, and tone lifts the ink floor and thickens the glyph mask (ascii-glyph.frag)
    readonly property var lightness: view.dark ? [0.34, 0.6, 0.86] : [0.4, 0.26, 0.14]
    readonly property real satBoost: view.dark ? 1 : 1.25
    readonly property vector4d tone: view.dark ? Qt.vector4d(0.4, 1, 0.16, 0) : Qt.vector4d(0.65, 0.6, 0.07, 0)
    function stop(i) {
        const c = view.config
        let h = 0, s = 0
        if (c && c.stops) {
            h = c.stops[i][0] / 360
            s = Math.min(1, c.stops[i][1] * view.satBoost)
        } else {
            const t = [Theme.prismSecondary, Theme.prismPrimary, Theme.prismTertiary][i]
            h = Math.max(0, t.hslHue)
            s = t.hslHue < 0 ? 0 : Math.min(0.7 * view.satBoost, t.hslSaturation * view.satBoost)
        }
        return Qt.hsla(h, s, view.lightness[i], 1)
    }
    readonly property color c0: view.stop(0)
    readonly property color c1: view.stop(1)
    readonly property color c2: view.stop(2)

    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("ASCII wallpaper")

    Loader {
        id: fx
        anchors.fill: parent
        active: view.gpu && view.config !== null
        sourceComponent: passes
    }

    Component {
        id: passes
        Item {
            readonly property int status: glyphPass.status === ShaderEffect.Error || fieldPass.status === ShaderEffect.Error ? ShaderEffect.Error : glyphPass.status
            readonly property string log: fieldPass.log + glyphPass.log

            // the glyph atlas: drawn once per font / cell / ramp, hidden by its texture
            Item {
                id: atlas
                width: 16 * view.cw
                height: 4 * view.ch
                Repeater {
                    model: view.glyphs
                    Text {
                        required property string modelData
                        required property int index
                        x: (index % 16) * view.cw
                        y: Math.floor(index / 16) * view.ch
                        width: view.cw
                        height: view.ch
                        text: modelData
                        color: Qt.rgba(1, 1, 1, 1)
                        font.family: Theme.fontMono
                        font.pixelSize: view.px
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
            ShaderEffectSource {
                id: atlasTex
                visible: false
                sourceItem: atlas
                hideSource: true
                smooth: false
            }

            // pass 1: one fragment a cell
            ShaderEffect {
                id: fieldPass
                width: view.cols
                height: view.rows
                blending: false
                property vector4d screen: Qt.vector4d(view.width, view.height, view.cw, view.ch)
                property vector4d grid: Qt.vector4d(view.cols, view.rows, view.config ? view.config.id : 0, view.time)
                property vector4d knobs: view.config ? Qt.vector4d(view.config.seed, view.config.density, view.config.scale, view.ramp.length) : Qt.vector4d(7, 1, 1, 10)
                property vector4d lens: view.lens
                property vector4d pulse: view.pulse
                fragmentShader: "ascii-field.frag.qsb"
            }
            ShaderEffectSource {
                id: cellTex
                visible: false
                sourceItem: fieldPass
                hideSource: true
                smooth: false
            }

            // pass 2: the glyphs, full size
            ShaderEffect {
                id: glyphPass
                anchors.fill: parent
                blending: false
                property vector4d screen: Qt.vector4d(view.width, view.height, view.cw, view.ch)
                property vector4d grid: Qt.vector4d(view.cols, view.rows, view.ramp.length, view.dark ? 0.9 : 1)
                property vector4d tone: view.tone
                property color base: Theme.base
                property color c0: view.c0
                property color c1: view.c1
                property color c2: view.c2
                property var atlas: atlasTex
                property var cells: cellTex
                fragmentShader: "ascii-glyph.frag.qsb"
            }
        }
    }
}
