import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellSlider — a thin line with a round knob: the volume in Inkwell's slim line.
Item {
    id: s
    property real value: 0                       // 0..1
    signal moved(real v)
    readonly property bool pressed: area.pressed
    height: 40
    activeFocusOnTab: visible
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Volume")
    Accessible.onIncreaseAction: s.moved(I.clamp(s.value + 0.05, 0, 1))
    Accessible.onDecreaseAction: s.moved(I.clamp(s.value - 0.05, 0, 1))
    Keys.onRightPressed: s.moved(I.clamp(s.value + 0.05, 0, 1))
    Keys.onLeftPressed: s.moved(I.clamp(s.value - 0.05, 0, 1))
    readonly property real span: s.width - 16
    Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: s.span; height: 2; radius: height / 2; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.2) }
    Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: s.span * I.clamp(s.value, 0, 1); height: 2; radius: height / 2; color: Theme.text }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: 8 + s.span * I.clamp(s.value, 0, 1) - width / 2
        width: 10; height: width; radius: width / 2
        color: Theme.text
        Rectangle { anchors.centerIn: parent; width: 18; height: width; radius: width / 2; color: "transparent"; border.width: 2; border.color: Theme.signal; visible: s.activeFocus }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.SizeHorCursor
        preventStealing: true
        function put(x) { s.moved(I.clamp((x - 8) / s.span, 0, 1)) }
        onPressed: mouse => put(mouse.x)
        onPositionChanged: mouse => put(mouse.x)
        onWheel: w => s.moved(I.clamp(s.value + (w.angleDelta.y || w.angleDelta.x) / 120 * 0.05, 0, 1))
    }
}
