import QtQuick
import qs.services

// EqBars — four bars that bounce while media plays (ported from the pen.dev shell sandbox island).
// They only move while `playing` and visible and reduced motion is off; otherwise they rest short and still.
Row {
    id: root
    property bool playing: false
    property color color: Theme.nominal
    readonly property bool moving: root.playing && root.visible && !Theme.reducedMotion
    spacing: Theme.spaceXxs
    height: 12
    Accessible.ignored: true

    Repeater {
        model: [420, 520, 380, 470]
        Rectangle {
            id: bar
            required property int modelData
            width: 2
            height: root.height
            color: root.color
            transform: Scale { id: lift; origin.y: bar.height; yScale: root.playing ? 0.55 : 0.25 }
            SequentialAnimation {
                running: root.moving
                loops: Animation.Infinite
                onRunningChanged: if (!running) lift.yScale = root.playing ? 0.55 : 0.25
                NumberAnimation { target: lift; property: "yScale"; to: 1; duration: bar.modelData; easing.type: Easing.InOutSine }
                NumberAnimation { target: lift; property: "yScale"; to: 0.2; duration: bar.modelData; easing.type: Easing.InOutSine }
            }
        }
    }
}
