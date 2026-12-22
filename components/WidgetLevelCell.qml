import QtQuick
import qs.services

// One data mark. Never enlarge a narrow day column or paint a backing under an outline.
Item {
    id: c
    property int level: 0
    property color color: Theme.text
    property bool hovered: false
    property color ringColor: Theme.text
    property QtObject visualCtx: null
    readonly property string visual: visualCtx ? visualCtx.visual : "original"
    readonly property real lv: Math.max(0, Math.min(4, level)) / 4
    readonly property bool tiny: Math.min(width, height) < 3
    readonly property bool split: !tiny && visual === "stencil" && level > 0
    readonly property bool dots: visual === "halftone" || visual === "particle"
    readonly property bool hollow: !tiny && visual === "wireframe"
    readonly property bool chrome: !tiny && visual === "liquid-chrome"
    readonly property bool paired: !tiny && visual === "holographic"
    Accessible.ignored: true

    Rectangle {
        id: body
        width: c.split ? Math.floor((c.width - 1) / 2)
             : c.dots ? c.width * (0.32 + c.lv * 0.68)
             : c.visual === "technical" ? c.width * 0.68 : c.width
        height: c.visual === "stencil" && !c.level ? Math.min(c.height, 1)
              : c.dots ? c.height * (0.32 + c.lv * 0.68)
              : c.visual === "editorial" ? c.height * (0.18 + c.lv * 0.82) : c.height
        x: c.split ? 0 : (c.width - width) / 2
        y: c.visual === "editorial" ? c.height - height : (c.height - height) / 2
        radius: c.dots || c.visual === "inkform" ? Math.min(width, height) / 2
              : c.visual === "original" ? Math.min(width, height) * 0.24 : 0
        color: c.hollow ? "transparent" : c.color
        border.width: c.hollow ? 1 : 0
        border.color: c.color
    }
    Rectangle {     // Wireframe: the level fills the open cell from its centre
        visible: c.hollow && c.level > 1
        anchors.centerIn: parent
        width: Math.max(1, Math.round((c.width - 4) * (c.lv - 0.1))); height: Math.max(1, Math.round((c.height - 4) * (c.lv - 0.1)))
        color: c.color
    }
    Rectangle {
        visible: c.split || c.paired || c.chrome || c.visual === "particle" || c.visual === "technical"
        x: c.split ? c.width - width : c.paired || c.visual === "particle" ? c.width - width : 0
        y: c.chrome ? c.height * 0.28 : 0
        width: c.split ? body.width : c.paired || c.visual === "particle" ? 1 : c.width
        height: c.split || c.paired ? c.height : 1
        color: c.split ? c.color : c.ringColor
        opacity: c.split ? 1 : 0.25 + 0.55 * c.lv
    }
    Rectangle {
        visible: c.hovered
        anchors.fill: parent
        color: "transparent"
        border.color: c.ringColor
        border.width: 1
    }
}
