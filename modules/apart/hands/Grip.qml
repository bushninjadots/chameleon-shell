import QtQuick
import qs.services

// Grip — a dot on a sheet that you pull: it sits on the edge it moves, and says what it is while you hold it.
// along: how far the edge moves, in the sheet's own pixels, for one unit of the value.
Item {
    id: grip
    required property string name
    property real px: 1                    // one pixel of the screen, in the sheet's
    property real value: 0
    property real from: 0
    property real to: 100
    property real step: 1
    property string unit: "px"
    property point along: Qt.point(1, 0)
    property bool sayBelow: false
    readonly property bool held: area.pressed
    signal moved(real v)
    function put(v) { const n = Math.max(from, Math.min(to, Math.round(v / step) * step)); if (Math.abs(n - value) > step / 2) moved(n) }

    width: 32 * px; height: width
    z: held ? 2 : 1
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: name
    Accessible.description: Math.round(value) + " " + unit
    Accessible.onIncreaseAction: put(value + step)
    Accessible.onDecreaseAction: put(value - step)
    Keys.onRightPressed: put(value + step)
    Keys.onUpPressed: put(value + step)
    Keys.onLeftPressed: put(value - step)
    Keys.onDownPressed: put(value - step)

    readonly property bool lit: held || area.containsMouse || activeFocus
    Rectangle {
        anchors.centerIn: parent
        width: 16 * grip.px; height: width; radius: width / 2; antialiasing: true
        scale: grip.lit ? 1.25 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
        color: grip.lit ? Theme.signal : Theme.text
        border.width: 3 * grip.px; border.color: Theme.base
    }
    Rectangle {
        visible: grip.lit
        anchors.horizontalCenter: parent.horizontalCenter
        y: grip.sayBelow ? parent.height + 2 * grip.px : -height - 2 * grip.px
        width: say.implicitWidth + 20 * grip.px; height: say.implicitHeight + 10 * grip.px; radius: Theme.corner(6) * grip.px
        color: Theme.base; border.width: grip.px; border.color: Qt.alpha(Theme.text, 0.26); antialiasing: true
        Text { id: say; anchors.centerIn: parent; textFormat: Text.PlainText; text: grip.name + "  " + Math.round(grip.value) + " " + grip.unit; color: Theme.text; font { family: Theme.font; pixelSize: Math.round(Theme.sizeText * grip.px) } }
    }
    MouseArea {
        id: area
        property point start
        property real was: 0
        anchors.fill: parent
        hoverEnabled: true; preventStealing: true
        cursorShape: grip.along.x && grip.along.y ? Qt.SizeFDiagCursor : grip.along.x ? Qt.SizeHorCursor : Qt.SizeVerCursor
        Accessible.ignored: true
        onPressed: e => { start = mapToItem(grip.parent, e.x, e.y); was = grip.value; grip.forceActiveFocus() }
        onPositionChanged: e => {
            if (!pressed) return
            const p = mapToItem(grip.parent, e.x, e.y), a = grip.along
            grip.put(was + ((p.x - start.x) * a.x + (p.y - start.y) * a.y) / (a.x * a.x + a.y * a.y))
        }
    }
}
