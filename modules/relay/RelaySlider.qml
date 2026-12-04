import QtQuick
import qs.services
import "../PenWheel.js" as PenWheel

// RelaySlider — the holo card's hairline slider (sandbox .rl-slider): 1 px track, 2 px accent fill, diamond knob.
// Drag or click to set; Left/Right (and wheel) step 5 %.
Item {
    id: root
    property real value: 0                       // 0..1
    property string label: ""
    signal moved(real value)

    width: parent ? parent.width : 200
    implicitHeight: 18
    activeFocusOnTab: true

    Accessible.role: Accessible.Slider
    Accessible.name: root.label
    Accessible.description: Math.round(root.value * 100) + " %"
    Keys.onLeftPressed: root.moved(Math.max(0, root.value - 0.05))
    Keys.onRightPressed: root.moved(Math.min(1, root.value + 0.05))

    Rectangle { y: root.height / 2; width: root.width; height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.2) }
    Rectangle { y: root.height / 2 - 1; width: root.width * root.value; height: 2; color: Theme.signal }
    Rectangle {
        x: root.width * root.value - 4; y: root.height / 2 - 4
        width: 8; height: 8; rotation: 45
        color: Theme.signal
        border.width: root.activeFocus ? 1 : 0
        border.color: Theme.text
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(px) { root.moved(Math.max(0, Math.min(1, px / Math.max(1, root.width)))) }
        onPressed: mouse => set(mouse.x)
        onPositionChanged: mouse => { if (pressed) set(mouse.x) }
        property real acc: 0
        onWheel: wheel => { const r = PenWheel.take(acc, wheel); acc = r.acc; if (r.steps) root.moved(Math.max(0, Math.min(1, root.value + 0.05 * r.steps))) }
    }
}
