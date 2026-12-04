import QtQuick
import QtQuick.Shapes
import qs.services
import "RelayGeom.js" as RG

// RelayDial — the desk's partial dial (sandbox .hw-dial): dashed 270° arc, a tick ring, the CPU load as a thick
// accent arc, and an orbit marker (stem, ring, "ORB" tag). The marker steps with the seconds (6°/s, eased) instead
// of spinning freely, so the desktop has no endless animation; static under reduced motion.
Item {
    id: root

    property real value: 0                       // 0..1
    property real orbit: 0                       // degrees
    property bool animate: true
    readonly property real k: width / 220        // drawn in the sandbox's 220-unit viewBox

    implicitWidth: 150
    implicitHeight: 150

    Accessible.role: Accessible.ProgressBar
    Accessible.name: qsTr("CPU load %1 %").arg(Math.round(root.value * 100))

    Item {
        width: 220; height: 220
        scale: root.k
        transformOrigin: Item.TopLeft

        Shape {
            anchors.fill: parent
            ShapePath {
                strokeColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.45)
                strokeWidth: 1.2
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [2 / 1.2, 4 / 1.2]
                PathAngleArc { centerX: 110; centerY: 110; radiusX: 86; radiusY: 86; startAngle: 135; sweepAngle: 270 }
            }
            ShapePath {
                strokeColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.6)
                strokeWidth: 1
                fillColor: "transparent"
                PathSvg { path: RG.tickRing(110, 110, 80, 48, 3, 4, 7) }
            }
            ShapePath {
                strokeColor: Theme.signal
                strokeWidth: 3
                fillColor: "transparent"
                PathAngleArc { centerX: 110; centerY: 110; radiusX: 86; radiusY: 86; startAngle: 135; sweepAngle: Math.max(0.1, 270 * root.value) }
            }
        }

        Item {                                     // orbit marker
            width: 220; height: 220
            rotation: root.orbit
            // clockwise always: the 59 -> 0 s wrap is one more 6° step, not a 354° sweep back
            Behavior on rotation { enabled: root.animate; RotationAnimation { direction: RotationAnimation.Clockwise; duration: Theme.animMs(600); easing.type: Easing.OutCubic } }
            Rectangle { x: 109.5; y: 18; width: 1; height: 18; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.4) }
            Rectangle { x: 103; y: 3; width: 14; height: 14; radius: 7; color: Theme.base; border.width: 1.2; border.color: Theme.text }
            Rectangle {
                x: 128; y: 2; width: 44; height: 16
                color: "transparent"; border.width: 1; border.color: Theme.signal
                Text {
                    anchors.centerIn: parent
                    text: "ORB"
                    color: Theme.signal
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeXs / 0.68     // renders at sizeXs after the dial's 150/220 scale
                    font.letterSpacing: 1
                }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 4
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.round(root.value * 100)
            color: Theme.text
            font.family: Theme.fontDisplay
            font.pixelSize: Theme.sizeXl * 1.5          // sandbox 40 viewBox units ≈ 27 px
            font.weight: Font.Medium
            font.features: Theme.fontFeatures
        }
        RelayMicro { anchors.horizontalCenter: parent.horizontalCenter; text: "LOAD %" }
    }
}
