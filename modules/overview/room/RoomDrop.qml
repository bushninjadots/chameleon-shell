pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "RoomMath.js" as RM

// RoomDrop — the place the window in your hand will take, lying on its workspace among the windows that make room for it.
// Where it would join another window as a tab, that window is lit and its tabs show along its top, yours the bright one.
Item {
    id: drop
    required property var ov                    // RoomOverview
    readonly property var hole: ov.plan ? ov.plan.hole : null
    property var last: null                     // fading out it stays where it was
    onHoleChanged: if (hole) last = hole
    readonly property var plane: ov.motion.rev >= 0 && last && ov.motion.planes[last.ws] || [0, 0, 0, 0]
    readonly property int tabs: last ? last.tabs : 0
    readonly property real fit: ov.fitOf(last ? last.ws : -1)
    function at(x, y) { return RM.project(plane, x * fit, y * fit, ov.width, ov.height) }
    function quad(x0, y0, x1, y1) { const p = [at(x0, y0), at(x1, y0), at(x1, y1), at(x0, y1)]; return p.concat([p[0]]).map(q => Qt.point(q.x, q.y)) }

    anchors.fill: parent
    z: -Math.round(plane[2]) + 1
    opacity: hole && !ov.landing ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.signal; strokeWidth: 2; joinStyle: ShapePath.MiterJoin
            fillColor: Qt.alpha(Theme.signal, drop.tabs > 0 ? 0.18 : 0.12)
            PathPolyline { path: { const h = drop.last; return h ? drop.quad(h.x - h.w / 2, h.y - h.h / 2, h.x + h.w / 2, h.y + h.h / 2) : [] } }
        }
    }
    Repeater {
        model: Math.min(8, drop.tabs)
        Shape {
            id: tab
            required property int index
            readonly property bool mine: index === Math.min(8, drop.tabs) - 1
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: 0; strokeColor: "transparent"
                fillColor: tab.mine ? Theme.signal : Qt.alpha(Theme.signal, 0.4)
                PathPolyline {
                    path: {
                        const h = drop.last, n = Math.min(8, drop.tabs)
                        if (!h || n < 1) return []
                        const m = 24, step = (h.w - 2 * m + 12) / n, x = h.x - h.w / 2 + m + tab.index * step, y = h.y - h.h / 2 + m
                        return drop.quad(x, y, x + step - 12, y + 26)
                    }
                }
            }
        }
    }
}
