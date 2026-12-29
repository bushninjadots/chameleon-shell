pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import ".."
import "../../../components/Geometry.js" as G

// CanvasSurface — preset-aware chassis for canvas plates, cards, HUD wings, and command bars.
// Neon Noir uses 8px chamfered CutShape with signal/hairline stroke; Classic uses rounded hairlines;
// Borders off (geometry.global.border "none") renders strictly borderless 0px square tonal planes with a subtle top accent line on focus/active.
Item {
    id: surface

    property bool active: false
    property bool highlight: false
    property bool showBrackets: false
    property real bgAlpha: 0.94
    property color accentOverride: Theme.signal
    property color fillBase: Theme.surface

    readonly property var globalGeo: ShellState.geometry.global || ({})
    readonly property bool borderless: globalGeo.border === "none"
    readonly property string borderMode: borderless ? "none" : G.panelBorder(globalGeo.border || "hairline")
    readonly property real chamfer: borderless ? 0 : Math.min(8, Math.max(0, Number(globalGeo.chamferSize ?? 0)))
    readonly property real radius: borderless || chamfer > 0 ? 0 : Math.min(8, Math.max(0, Number(globalGeo.cornerRadius ?? 8)))
    readonly property real strokeW: borderless || borderMode === "none" ? 0
        : (active || highlight) ? 1.5 : ShellState.lineless ? 0 : Math.max(0, Number(globalGeo.borderSize ?? 1))
    readonly property color strokeColor: {
        if (borderless || borderMode === "none") return "transparent"
        if (active || highlight) return surface.accentOverride
        const base = globalGeo.borderColor ? Theme.namedColor(globalGeo.borderColor, Theme.decor)
            : (borderMode === "accent" || borderMode === "glow") ? Theme.namedColor(globalGeo.accent || "", Theme.decor)
            : Theme.hairline
        return Qt.rgba(base.r, base.g, base.b, Math.min(base.a, 0.38))
    }
    readonly property color fillColor: Qt.rgba(fillBase.r, fillBase.g, fillBase.b, bgAlpha)

    CutShape {
        visible: !surface.borderless && surface.chamfer > 0
        anchors.fill: parent
        tl: surface.chamfer
        tr: surface.chamfer
        bl: surface.chamfer
        br: surface.chamfer
        fill: surface.fillColor
        stroke: surface.strokeColor
        strokeWidth: surface.strokeW
        dashed: surface.borderMode === "dashed"
    }

    Rectangle {
        visible: surface.borderless || surface.chamfer <= 0
        anchors.fill: parent
        radius: surface.radius
        color: surface.fillColor
        border.width: surface.strokeW
        border.color: surface.strokeColor
    }

    Rectangle {
        visible: surface.borderless && (surface.active || surface.highlight)
        x: 0; y: 0; width: parent.width; height: 2
        color: surface.accentOverride
    }

    // Corner targeting brackets on active / hovered-target cards (suppressed with borders off)
    Repeater {
        model: surface.showBrackets && !surface.borderless ? 4 : 0
        Item {
            required property int index
            readonly property real len: 11
            readonly property real th: 2
            readonly property real off: 5
            x: index % 2 === 0 ? -off : surface.width + off - len
            y: index < 2 ? -off : surface.height + off - len
            width: len; height: len
            Rectangle {
                x: 0; y: parent.index < 2 ? 0 : parent.len - parent.th
                width: parent.len; height: parent.th; color: surface.accentOverride
            }
            Rectangle {
                x: parent.index % 2 === 0 ? 0 : parent.len - parent.th; y: 0
                width: parent.th; height: parent.len; color: surface.accentOverride
            }
        }
    }
}
