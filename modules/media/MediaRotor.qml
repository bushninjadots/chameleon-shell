import QtQuick
import qs.services

Item {
    id: rotor
    property bool playing: false
    implicitWidth: 18
    implicitHeight: 18

    Rectangle {
        id: disc
        anchors.fill: parent
        radius: width / 2
        color: Theme.base
        border.color: Theme.hairline
        Repeater {
            model: [0.73, 0.49]
            Rectangle {
                required property real modelData
                anchors.centerIn: parent
                width: parent.width * modelData
                height: width
                radius: width / 2
                color: "transparent"
                border.color: Theme.elevated
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: disc.width * 0.28; height: width; radius: width / 2
            color: rotor.playing ? Theme.nominal : Theme.muted
        }
        Rectangle {
            x: disc.width * 0.59; y: disc.height * 0.23
            width: 2; height: 3; color: Theme.textSecondary
        }
    }

    RotationAnimator {
        target: disc
        from: 0; to: 360; duration: 2400; loops: Animation.Infinite
        running: rotor.visible && rotor.playing && !Theme.reducedMotion
    }
}
