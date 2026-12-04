import QtQuick
import qs.services
import "../PenWheel.js" as PenWheel

// HubSlider — the hub's range input (sandbox input[type=range]): hairline track, primary fill and knob, focus ring
// in signal. Drag or click to set; arrows / wheel step `stepSize`. Emits moved(0..1); the caller writes the service.
Item {
    id: s
    property real value: 0
    property string label: ""
    property string valueText: Math.round(s.value * 100) + " %"
    property real stepSize: 0.05
    signal moved(real value)

    function emitAt(v) { s.moved(Math.max(0, Math.min(1, v))) }

    implicitHeight: 24
    activeFocusOnTab: enabled
    opacity: enabled ? 1 : 0.43
    Accessible.role: Accessible.Slider
    Accessible.name: s.label
    Accessible.description: s.valueText
    Accessible.onIncreaseAction: s.emitAt(s.value + s.stepSize)
    Accessible.onDecreaseAction: s.emitAt(s.value - s.stepSize)
    Keys.onLeftPressed: s.emitAt(s.value - s.stepSize)
    Keys.onDownPressed: s.emitAt(s.value - s.stepSize)
    Keys.onRightPressed: s.emitAt(s.value + s.stepSize)
    Keys.onUpPressed: s.emitAt(s.value + s.stepSize)

    readonly property real v: Math.max(0, Math.min(1, s.value))
    Rectangle {
        y: Math.round(s.height / 2) - 1
        width: s.width; height: 2; radius: 1
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
    }
    Rectangle {
        y: Math.round(s.height / 2) - 1
        width: s.width * s.v; height: 2; radius: 1
        color: Theme.text
    }
    Rectangle {
        x: Math.round(s.width * s.v - width / 2); y: Math.round((s.height - height) / 2)
        width: 11; height: 11; radius: 5.5
        color: Theme.text
        border.width: s.activeFocus ? 2 : 0
        border.color: Theme.signal
    }
    MouseArea {
        anchors.fill: parent
        enabled: s.enabled
        cursorShape: Qt.PointingHandCursor
        function set(px) { s.emitAt(px / Math.max(1, s.width)) }
        onPressed: mouse => { s.forceActiveFocus(Qt.MouseFocusReason); set(mouse.x) }
        onPositionChanged: mouse => { if (pressed) set(mouse.x) }
        property real acc: 0
        onWheel: wheel => { const r = PenWheel.take(acc, wheel); acc = r.acc; if (r.steps) s.emitAt(s.value + r.steps * s.stepSize) }
    }
}
