pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WidgetBar — one bar of a desktop widget chart (skyline, rhythm, vitals, spectrum columns, seek bars) drawn in the
// widget Visual (services/widgets/WidgetVisuals.js). Grows up from the bottom edge; horizontal: right from the left edge.
// The length is always value × span: a visual changes the marks, never the reading.
Item {
    id: bar
    property real value: 0
    property bool horizontal: false
    property color color: Theme.prismPrimary
    property color tipColor: color               // the far end of the gradient
    property color shine: Theme.text             // chrome highlight
    property real corner: 3                      // Original only
    property int seed: 0                         // Particle: the bar's index, so neighbours don't share one scatter
    property QtObject visualCtx: null
    readonly property string visual: visualCtx ? visualCtx.visual : "original"
    readonly property real across: horizontal ? height : width
    readonly property real span: horizontal ? width : height
    readonly property real len: Math.max(0, Math.min(1, value)) * span
    readonly property bool tiny: across < 3      // too thin for a pattern: a plain bar
    readonly property bool dots: !tiny && (visual === "halftone" || visual === "particle")
    readonly property bool blocks: !tiny && (visual === "stencil" || visual === "brutalist")
    readonly property bool hollow: !tiny && visual === "wireframe"
    readonly property bool stem: !tiny && (visual === "technical" || visual === "editorial")
    Accessible.ignored: true

    Item {     // drawn standing up; horizontal turns it a quarter clockwise, on whole pixels
        id: v
        width: bar.across; height: bar.span
        transform: [Rotation { angle: bar.horizontal ? 90 : 0 }, Translate { x: bar.horizontal ? bar.width : 0 }]

        Repeater {     // Holographic: spectral edges either side of the core
            model: !bar.tiny && bar.visual === "holographic" ? [-1, 1] : 0
            Rectangle {
                required property int modelData
                x: modelData; y: v.height - bar.len; width: v.width; height: bar.len
                color: modelData < 0 ? Theme.prismSecondary : Theme.prismTertiary
                opacity: 0.6
            }
        }
        Rectangle {
            id: body
            visible: !bar.dots && !bar.blocks && bar.len > 0
            width: bar.stem ? Math.max(1, Math.round(v.width * (bar.visual === "technical" ? 0.4 : 0.24))) : v.width
            height: bar.len
            x: Math.round((v.width - width) / 2); y: v.height - height
            opacity: bar.stem ? 0.62 : 1
            radius: bar.visual === "inkform" ? Math.min(width, height) / 2 : bar.visual === "original" ? Math.min(bar.corner, width / 2) : 0
            color: "transparent"
            border.width: bar.hollow ? 1 : 0
            border.color: bar.color
            gradient: bar.hollow ? null : ramp
            Gradient {
                id: ramp
                GradientStop { position: 0.0; color: bar.tipColor }
                GradientStop { position: 1.0; color: bar.color }
            }
        }
        Rectangle {     // Liquid Chrome: a reflective band along the bar
            visible: !bar.tiny && bar.visual === "liquid-chrome" && bar.len > 2
            x: Math.max(1, Math.round(v.width * 0.18)); y: body.y + 1
            width: Math.max(1, Math.round(v.width * 0.2)); height: Math.max(0, bar.len - 2)
            color: bar.shine; opacity: 0.55
        }
        Rectangle {     // Technical / Editorial: the reading is the head mark
            visible: bar.stem && bar.len > 0
            y: v.height - Math.max(height, bar.len)
            width: v.width; height: bar.visual === "technical" ? 1 : Math.min(3, Math.max(2, v.width / 4))
            color: bar.tipColor
        }
        Rectangle {
            visible: bar.stem && bar.visual === "technical"
            y: v.height - 1; width: v.width; height: 1; color: bar.color; opacity: 0.5
        }
        Repeater {     // Stencil bridges / Brutalist blocks
            id: blockRep
            readonly property real pitch: bar.visual === "stencil" ? 11 : Math.max(10, Math.min(18, v.width))
            readonly property real gap: 2
            model: bar.blocks ? Math.ceil(v.height / pitch) : 0
            Rectangle {
                required property int index
                readonly property real from: index * blockRep.pitch
                readonly property real part: Math.max(0, Math.min(blockRep.pitch - blockRep.gap, bar.len - from))
                visible: part > 0
                y: v.height - from - part; width: v.width; height: part
                color: Qt.tint(bar.color, Qt.rgba(bar.tipColor.r, bar.tipColor.g, bar.tipColor.b, (index + 0.5) * blockRep.pitch / Math.max(1, v.height)))
            }
        }
        Repeater {     // Halftone screen / Particle points
            id: dotRep
            readonly property int cols: Math.max(1, Math.round(v.width / 9))
            readonly property real pitch: Math.max(4, v.width / cols)
            readonly property int rows: Math.max(1, Math.floor(v.height / pitch))
            model: bar.dots ? cols * rows : 0
            Rectangle {
                required property int index
                readonly property int row: Math.floor(index / dotRep.cols)
                readonly property real u: (row + 0.5) / dotRep.rows
                readonly property bool part: bar.visual === "particle"
                readonly property int n: index + bar.seed * 7      // scatter position
                visible: row === 0 ? bar.len > 0 : (row + 0.5) * dotRep.pitch <= bar.len
                width: dotRep.pitch * (part ? 0.34 + 0.16 * ((n * 5 + bar.seed) % 3) : 0.86 - 0.34 * u); height: width; radius: width / 2
                x: (index % dotRep.cols + 0.5) * (v.width / dotRep.cols) - width / 2 + (part ? Math.sin(n * 2.39996) * dotRep.pitch * 0.22 : 0)
                y: v.height - (row + 0.5) * dotRep.pitch - height / 2 + (part ? Math.cos(n * 2.39996) * dotRep.pitch * 0.22 : 0)
                color: Qt.tint(bar.color, Qt.rgba(bar.tipColor.r, bar.tipColor.g, bar.tipColor.b, u))
            }
        }
    }
}
