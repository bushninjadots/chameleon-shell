import QtQuick
import qs.services
import qs.components

// MusicSlider — 4 px rail with a 16 px knob (1.25× on hover/drag) for Inkform Music's seek and volume. Drag scrubs
// with a local value; `moved` fires live (volume), `committed` on release / key (seek). Read-only hides the knob.
Item {
    id: s
    property real value: 0
    property bool readOnly: false
    property color fillColor: Theme.prismPrimary
    property string label: ""
    property real step: 0.03
    property bool dragging: false
    property real _dragV: 0
    readonly property real shown: dragging ? _dragV : Math.max(0, Math.min(1, value))
    signal moved(real v)
    signal committed(real v)

    implicitHeight: 20
    activeFocusOnTab: !readOnly
    Accessible.role: Accessible.Slider
    Accessible.name: s.label
    Accessible.onIncreaseAction: s.nudge(s.step)
    Accessible.onDecreaseAction: s.nudge(-s.step)

    function nudge(d) {
        if (readOnly) return
        const v = Math.max(0, Math.min(1, value + d))
        moved(v); committed(v)
    }
    function _at(x) { return Math.max(0, Math.min(1, x / Math.max(1, width))) }
    Keys.onLeftPressed: e => { s.nudge(-s.step); e.accepted = true }
    Keys.onRightPressed: e => { s.nudge(s.step); e.accepted = true }
    Keys.onUpPressed: e => { s.nudge(s.step); e.accepted = true }
    Keys.onDownPressed: e => { s.nudge(-s.step); e.accepted = true }

    Rectangle {
        id: rail
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        radius: Theme.radiusXs
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
    }
    Rectangle {
        anchors { left: rail.left; verticalCenter: rail.verticalCenter }
        width: Math.round(rail.width * s.shown)
        height: 4
        radius: Theme.radiusXs
        color: s.fillColor
    }
    Rectangle {
        visible: !s.readOnly
        width: 16
        height: 16
        radius: Theme.radiusXl
        x: Math.round(s.shown * s.width - 8)
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.text
        scale: ma.containsMouse || s.dragging ? 1.25 : 1
        Behavior on scale { NumberAnimation { duration: Theme.animMs(150); easing.type: Easing.OutCubic } }
    }
    FocusRing { shown: s.activeFocus; controlRadius: 4 }
    MouseArea {
        id: ma
        anchors { fill: parent; topMargin: -6; bottomMargin: -6 }
        hoverEnabled: true
        enabled: !s.readOnly
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: m => { s._dragV = s._at(m.x); s.dragging = true; s.moved(s._dragV) }
        onPositionChanged: m => { if (pressed) { s._dragV = s._at(m.x); s.moved(s._dragV) } }
        onReleased: { s.dragging = false; s.committed(s._dragV) }
        onCanceled: s.dragging = false
    }
}
