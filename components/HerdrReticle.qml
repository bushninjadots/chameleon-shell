import QtQuick
import QtQuick.Shapes
import qs.services

// Concentric orbital reticle (Figma Herdr/Reticle): segmented tick ring, 3 index pips, crosshair.
// mode: "idle" (muted) | "working" (nominal, ring breathes slowly) | "needs" (signal). Animates only while visible.
Item {
    id: root
    property string mode: "idle"
    property real size: 16
    readonly property color ink: mode === "needs" ? Theme.signal : mode === "working" ? Theme.nominal : Theme.muted
    readonly property color pipInk: mode === "working" ? Theme.text : ink
    readonly property bool spinning: mode === "working" && root.visible && !Theme.reducedMotion

    implicitWidth: size
    implicitHeight: size
    Accessible.role: Accessible.Indicator
    Accessible.name: mode === "needs" ? qsTr("Agents need you") : mode === "working" ? qsTr("Agents working") : qsTr("Agents idle")

    Item {
        id: ring
        anchors.fill: parent
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: root.ink   // hairline ring at every size

                strokeWidth: 1
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [2.2, 1.8]
                PathAngleArc {
                    centerX: root.size / 2; centerY: root.size / 2
                    radiusX: root.size / 2 - 1.5; radiusY: root.size / 2 - 1.5
                    startAngle: 0; sweepAngle: 360
                }
            }
        }
        // working: a slow breath, not a spin (quiet in the bar); render thread, only while visible
        SequentialAnimation on opacity {
            running: root.spinning
            loops: Animation.Infinite
            alwaysRunToEnd: true
            OpacityAnimator { from: 1; to: 0.45; duration: 1600; easing.type: Easing.InOutSine }
            OpacityAnimator { from: 0.45; to: 1; duration: 1600; easing.type: Easing.InOutSine }
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        scale: root.size / 20
        transformOrigin: Item.TopLeft
        ShapePath {   // three index pips at 0°, 120°, 240°, pointing in
            strokeColor: "transparent"
            fillColor: root.pipInk
            PathSvg { path: "M8.4 0.8 L11.6 0.8 L10 3.4 Z M18.77 13.21 L17.17 15.99 L15.72 13.3 Z M2.83 15.99 L1.23 13.21 L4.28 13.3 Z" }
        }
        ShapePath {   // crosshair
            strokeColor: root.ink
            strokeWidth: 1
            fillColor: "transparent"
            PathSvg { path: "M10 6.5V8.5M10 11.5V13.5M6.5 10H8.5M11.5 10H13.5" }
        }
    }
    Rectangle {
        width: 2; height: 2; radius: 1
        anchors.centerIn: parent
        color: root.ink
    }
}
