import QtQuick

// UnlockWipe — R10 staggered chassis-column transition on lockscreen unlock.
// Self-contained inside lock/ with zero qs.* imports so lock reliability stays independent.
Item {
    id: wipe
    property bool active: false
    property bool reducedMotion: false
    property color baseColor: "#111214"
    property color lineColor: "#38E5E5E5"
    property color accentColor: "#FF4D29"
    property int columns: 12

    visible: active && !reducedMotion
    z: 20
    clip: true

    Repeater {
        model: wipe.columns
        Item {
            id: col
            required property int index
            readonly property real colW: Math.ceil(wipe.width / wipe.columns)
            property bool launched: false
            x: index * colW
            width: colW + 1
            height: wipe.height

            Connections {
                target: wipe
                function onActiveChanged() {
                    if (wipe.active && !wipe.reducedMotion) delay.restart()
                    else { delay.stop(); slide.stop(); col.launched = false; colShift.y = 0; colRect.opacity = 1 }
                }
            }
            Timer {
                id: delay
                interval: col.index * 28
                onTriggered: { col.launched = true; slide.restart() }
            }
            Rectangle {
                id: colRect
                anchors.fill: parent
                color: wipe.baseColor
                Rectangle { width: 1; height: parent.height; color: wipe.lineColor; opacity: 0.45 }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: wipe.accentColor; opacity: 0.75 }
                transform: Translate { id: colShift; y: 0 }
                ParallelAnimation {
                    id: slide
                    NumberAnimation { target: colShift; property: "y"; from: 0; to: -col.height; duration: 220; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: colRect; property: "opacity"; from: 0.96; to: 0; duration: 220; easing.type: Easing.InCubic }
                }
            }
        }
    }
}
