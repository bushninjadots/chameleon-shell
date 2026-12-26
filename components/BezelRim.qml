import QtQuick
import QtQuick.Shapes
import qs.services

// BezelRim — the screen frame's line at rest (ScreenBezelLayer): glow halo, dark keyline, rim. An open panel that hangs from
// the frame carries the line on round itself, so the line leaves out the panel's mouth, as a bar's own border does.
Item {
    id: rim
    required property var finish            // BezelPaint.finish
    required property color rimColor
    required property var keyline
    required property string svg
    property var topMouth: null             // { x0, x1, edge, … } (FrameLinkReporter), or null
    property var bottomMouth: null
    readonly property bool cut: topMouth !== null || bottomMouth !== null
    readonly property var regions: {
        const W = rim.width, H = rim.height, t = rim.topMouth, b = rim.bottomMouth, out = []
        const y0 = t ? Math.ceil(t.edge) + 2 : 0, y1 = b ? Math.floor(H - b.edge) - 2 : H
        const sides = (m, y, h) => {
            const l = Math.round(m.x0), r = Math.round(m.x1)
            out.push({ x: 0, y: y, w: Math.max(0, l), h: h }, { x: r, y: y, w: Math.max(0, W - r), h: h })
        }
        out.push({ x: 0, y: y0, w: W, h: Math.max(0, y1 - y0) })
        if (t) sides(t, 0, y0)
        if (b) sides(b, y1, H - y1)
        return out
    }

    Repeater {
        model: rim.regions.length           // a count: a mouth that widens moves the pieces, it does not rebuild them
        Item {
            id: piece
            required property int index
            readonly property var box: rim.regions[piece.index] || ({ x: 0, y: 0, w: 0, h: 0 })
            x: box.x; y: box.y; width: box.w; height: box.h
            clip: rim.cut
            Shape {
                x: -piece.x; y: -piece.y; width: rim.width; height: rim.height
                preferredRendererType: Shape.CurveRenderer
                ShapePath {                                     // glow halo under the rim
                    fillColor: "transparent"
                    strokeColor: rim.finish.border === "glow" ? Qt.rgba(rim.rimColor.r, rim.rimColor.g, rim.rimColor.b, 0.18) : "transparent"
                    strokeWidth: rim.finish.borderWidth + 3
                    PathSvg { path: rim.finish.border === "glow" ? rim.svg : "" }
                }
                ShapePath {                                     // dark edge each side of a thin line, as on every other outline
                    fillColor: "transparent"
                    strokeColor: rim.keyline.width > 0 ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, rim.keyline.alpha * rim.rimColor.a) : "transparent"
                    strokeWidth: Math.max(0.01, rim.keyline.width)
                    PathSvg { path: rim.keyline.width > 0 ? rim.svg : "" }
                }
                ShapePath {                                     // rim
                    fillColor: "transparent"
                    strokeColor: rim.rimColor
                    strokeWidth: rim.finish.borderWidth
                    PathSvg { path: rim.svg }
                }
            }
        }
    }
}
