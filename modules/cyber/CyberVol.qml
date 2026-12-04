import QtQuick
import QtQuick.Shapes
import qs.services
import "CyberMath.js" as CM

// CyberVol — rotary volume dial (sandbox .cb-vol): 270° arc from 7:30, pointer in the second accent, readout or MUTE.
// Wheel ±4 %, drag up/down (0.8 %/px after a 3 px dead zone); a click without drag (dial or readout) opens the Control
// Hub's audio mixer, middle click mutes. Keyboard: Up/Down nudge, Return/Space open the mixer, M mutes.
Row {
    id: vol
    readonly property real level: AudioService.volume
    readonly property bool muted: AudioService.muted
    readonly property real a1: -225 + (muted ? 0 : level) * 270
    spacing: 7
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: "Volume " + (muted ? "muted" : Math.round(level * 100) + " percent") + ". Activate to open the audio mixer, M to mute"
    Accessible.focusable: true
    Accessible.onIncreaseAction: vol.nudge(1)
    Accessible.onDecreaseAction: vol.nudge(-1)
    Accessible.onPressAction: vol.openMixer()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Right) { vol.nudge(1); event.accepted = true }
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Left) { vol.nudge(-1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { vol.openMixer(); event.accepted = true }
        else if (event.key === Qt.Key_M) { AudioService.toggleMute(); event.accepted = true }
    }
    function openMixer() { Ui.openHub("audio") }
    function nudge(dir) { AudioService.setVolume(CM.clamp(vol.level + dir * 0.04, 0, 1)) }

    Item {
        width: 24; height: 24
        anchors.verticalCenter: parent.verticalCenter
        Shape {
            anchors.fill: parent
            ShapePath {   // dotted ring
                strokeColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.15)
                strokeWidth: 1; fillColor: "transparent"
                strokeStyle: ShapePath.DashLine; dashPattern: [1.2, 2.6]
                PathAngleArc { centerX: 12; centerY: 12; radiusX: 9.5; radiusY: 9.5; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {   // level arc
                strokeColor: vol.muted || vol.level <= 0 ? "transparent" : Theme.signal
                strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                PathAngleArc { centerX: 12; centerY: 12; radiusX: 9.5; radiusY: 9.5; startAngle: -225; sweepAngle: Math.max(0.01, vol.a1 + 225) }
            }
        }
        Rectangle {   // pointer
            x: 11.2; y: 4.3; width: 1.6; height: 7.7
            color: Theme.nominal
            transformOrigin: Item.Bottom
            rotation: vol.a1 + 90
            antialiasing: true
            Behavior on rotation { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.SizeVerCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            property real y0: 0
            property real v0: 0
            property bool moved: false
            onPressed: mouse => { vol.forceActiveFocus(); y0 = mouse.y; v0 = vol.level; moved = mouse.button !== Qt.LeftButton }
            onPositionChanged: mouse => {
                const dy = y0 - mouse.y
                if (Math.abs(dy) > 3) moved = true
                if (moved && (mouse.buttons & Qt.LeftButton)) AudioService.setVolume(CM.clamp(v0 + dy * 0.008, 0, 1))
            }
            onReleased: mouse => { if (mouse.button === Qt.MiddleButton) AudioService.toggleMute(); else if (!moved) vol.openMixer() }
            onWheel: wheel => { const d = wheel.angleDelta.y; if (d !== 0) vol.nudge(d > 0 ? 1 : -1) }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        text: vol.muted ? "MUTE" : CM.pad3(vol.level * 100)
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd
        color: vol.muted ? Theme.textSecondary : Theme.text
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: mouse => mouse.button === Qt.MiddleButton ? AudioService.toggleMute() : vol.openMixer()
            onWheel: wheel => { const d = wheel.angleDelta.y; if (d !== 0) vol.nudge(d > 0 ? 1 : -1) }
        }
    }
}
