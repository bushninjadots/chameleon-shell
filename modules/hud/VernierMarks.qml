pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services

// VernierMarks — static calibration geometry of OpticalGaugeWidget's 24×72 vernier, drawn once by the scene graph.
// Two instances sandwich the live Canvas: stack "under" = chassis base + band-2 calibration field,
// stack "over" = band separators, graduated right-edge ticks, chassis outline. The Canvas paints only live values.
Item {
    id: m
    property string stack: "under"            // under | over
    property color accentColor: Theme.signal
    readonly property int w: Math.round(width)
    readonly property int h: Math.round(height)
    readonly property int b2Top: Math.round(h * 0.36)
    readonly property int b2Bot: Math.round(h * 0.64)
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, c.a * a) }   // like Canvas globalAlpha: multiplies the token's own alpha
    function ticks(major) {
        let d = ""
        for (let y = 2; y < h - 1; y += 4) if ((y % 20 === 2) === major) d += "M " + (w - (major ? 8 : 4)) + " " + (y + 0.5) + " L " + (w - 1) + " " + (y + 0.5) + " "
        return d
    }

    // ── under the Canvas ──
    Rectangle { visible: m.stack === "under"; anchors.fill: parent; color: Theme.base }
    Repeater {        // band 2: vernier calibration field, a 9×2 bar every 3px, filling upward
        model: m.stack === "under" ? Math.max(0, Math.floor((m.b2Bot - 2 - m.b2Top) / 3) + 1) : 0
        Rectangle {
            required property int index
            x: 3; y: m.b2Bot - 2 - index * 3; width: 9; height: 2
            color: Theme.elevated; opacity: 0.45
        }
    }

    // ── over the Canvas ──
    Shape {
        visible: m.stack === "over"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {   // band separators at 33.5% / 66.5%
            strokeColor: m.alpha(m.accentColor, 0.7); strokeWidth: 1; fillColor: "transparent"
            PathSvg { path: { const s1 = Math.round(m.h * 0.335) + 0.5, s2 = Math.round(m.h * 0.665) + 0.5
                              return "M 2 " + s1 + " L " + (m.w - 2) + " " + s1 + " M 2 " + s2 + " L " + (m.w - 2) + " " + s2 } }
        }
        ShapePath {   // minor ticks every 4px
            strokeColor: m.alpha(Theme.hairline, 0.7); strokeWidth: 1; fillColor: "transparent"
            PathSvg { path: m.ticks(false) }
        }
        ShapePath {   // major ticks every 20px
            strokeColor: m.alpha(Theme.textSecondary, 0.85); strokeWidth: 1; fillColor: "transparent"
            PathSvg { path: m.ticks(true) }
        }
    }
    Rectangle { visible: m.stack === "over"; anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.hairline }
}
