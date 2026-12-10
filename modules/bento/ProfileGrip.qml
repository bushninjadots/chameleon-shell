import QtQuick
import qs.services

// ProfileGrip — an EDIT LAYOUT resize handle on the profile card. Drag reports the offset since the press in screen
// pixels (the card resizes under the pointer, so local coordinates would drift); arrow keys step it instead.
Item {
    id: grip
    property string label: ""
    property bool horizontal: false          // the grip bar's orientation (a right-edge handle stands upright)
    property int cursor: Qt.SizeVerCursor
    readonly property bool dragging: area.pressed
    signal moved(real dx, real dy)
    signal released(real dx, real dy)
    signal stepped(int dx, int dy)

    implicitWidth: horizontal ? 8 : 34
    implicitHeight: horizontal ? 34 : 8
    activeFocusOnTab: visible
    Accessible.role: Accessible.Slider
    Accessible.name: grip.label
    Keys.onPressed: e => {
        const d = e.key === Qt.Key_Left ? [-1, 0] : e.key === Qt.Key_Right ? [1, 0] : e.key === Qt.Key_Up ? [0, -1] : e.key === Qt.Key_Down ? [0, 1] : null
        if (!d) return
        grip.stepped(d[0], d[1])
        e.accepted = true
    }

    Rectangle {
        anchors.centerIn: parent
        width: grip.horizontal ? 4 : 26
        height: grip.horizontal ? 26 : 4
        radius: Theme.radiusXs
        color: grip.activeFocus || area.pressed ? Theme.signal : area.containsMouse ? Theme.text : Theme.textSecondary
        border.width: 1
        border.color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.8)
    }
    MouseArea {
        id: area
        property point origin: Qt.point(0, 0)
        anchors.fill: parent
        anchors.margins: -5
        hoverEnabled: true
        preventStealing: true
        cursorShape: grip.cursor
        onPressed: e => { grip.forceActiveFocus(Qt.MouseFocusReason); area.origin = area.mapToGlobal(e.x, e.y) }
        onPositionChanged: e => {
            if (!pressed) return
            const p = area.mapToGlobal(e.x, e.y)
            grip.moved(p.x - area.origin.x, p.y - area.origin.y)
        }
        onReleased: e => {
            const p = area.mapToGlobal(e.x, e.y)
            grip.released(p.x - area.origin.x, p.y - area.origin.y)
        }
    }
}
