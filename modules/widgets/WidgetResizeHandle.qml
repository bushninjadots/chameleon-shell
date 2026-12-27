import QtQuick
import qs.services
import "../../services/widgets/WidgetLayoutMath.js" as WM

// WidgetResizeHandle — one of the eight handles on the selected desktop widget. ex / ey say which edge it moves
// (-1 left or top, 1 right or bottom, 0 neither); the opposite edge stays put. Shift while dragging turns the grid off.
Item {
    id: handle
    required property var overlay      // WidgetEditOverlay
    required property int ex
    required property int ey
    readonly property bool corner: ex !== 0 && ey !== 0
    readonly property bool hot: grab.containsMouse || grab.pressed
    x: ex < 0 ? 0 : ex > 0 ? overlay.width : overlay.width / 2
    y: ey < 0 ? 0 : ey > 0 ? overlay.height : overlay.height / 2

    Rectangle {
        anchors.centerIn: parent
        width: handle.corner ? 10 : handle.ex === 0 ? 26 : 6
        height: handle.corner ? 10 : handle.ey === 0 ? 26 : 6
        radius: Theme.corner(3)
        color: handle.hot ? Theme.text : Theme.signal
        border.width: 1; border.color: Theme.base
        scale: handle.hot ? 1.2 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animMs(90); easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: grab
        anchors.centerIn: parent
        width: handle.ex === 0 ? Math.max(24, handle.overlay.width - 48) : 22
        height: handle.ey === 0 ? Math.max(24, handle.overlay.height - 48) : 22
        hoverEnabled: true
        preventStealing: true
        cursorShape: handle.ex === 0 ? Qt.SizeVerCursor : handle.ey === 0 ? Qt.SizeHorCursor
            : handle.ex === handle.ey ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Resize widget")
        Accessible.description: qsTr("Or hold Alt and press the arrow keys")
        property point start
        property var from: null
        onPressed: m => {
            start = mapToItem(handle.overlay.host.parent, m.x, m.y)
            const h = handle.overlay.host
            from = { x: h.x, y: h.y, w: h.width, h: h.height }
        }
        onPositionChanged: m => {
            if (!pressed || !from) return
            const pt = mapToItem(handle.overlay.host.parent, m.x, m.y), h = handle.overlay.host
            handle.overlay.resized = true
            const r = WM.resizeRect(from, handle.ex, handle.ey, pt.x - start.x, pt.y - start.y, h.bounds, FrameDock.limits(h.widgetData, h.edge, h.spec),
                (m.modifiers & Qt.ShiftModifier) ? 1 : WM.GRID)
            handle.overlay.preview(h.hung ? FrameDock.resize(h.outputName, h.widgetData.id, r) : r)
        }
        onReleased: { from = null; handle.overlay.commit() }
        onCanceled: { from = null; handle.overlay.restore(); FrameDock.done() }
    }
}
