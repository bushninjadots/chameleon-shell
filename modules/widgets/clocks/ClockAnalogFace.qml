pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../content"

// ClockAnalogFace — Precision GPU CurveRenderer orbital analog dial colored by Matugen tokens.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null
    readonly property QtObject vis: host?.widgetVisual ?? null
    readonly property bool motionOn: vis ? vis.motionOn : !Theme.reducedMotion
    readonly property bool bare: !!host?.isFrameless

    readonly property real dialSize: Math.max(72, Math.min(width, height) - 8)
    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property int hr: face.host ? (face.host.hourVal % 12) : 0
    readonly property int mn: face.host ? face.host.minVal : 0
    readonly property int sc: face.host ? face.host.secVal : 0
    readonly property real hrAngle: hr * 30 + mn * 0.5
    readonly property real mnAngle: mn * 6 + sc * 0.1
    readonly property real scAngle: sc * 6

    Item {
        id: dial
        anchors.centerIn: parent
        width: face.dialSize
        height: face.dialSize

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Qt.rgba(face.p1.r, face.p1.g, face.p1.b, 0.42)
                strokeWidth: 1.8
                // frameless: no dial plate, only the rings and marks
                fillColor: face.host && face.host.isFrameless ? "transparent" : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.36)
                PathAngleArc {
                    centerX: dial.width / 2
                    centerY: dial.height / 2
                    radiusX: dial.width / 2 - 4
                    radiusY: dial.height / 2 - 4
                    startAngle: 0
                    sweepAngle: 360
                }
            }
            ShapePath {
                strokeColor: Qt.rgba(face.p2.r, face.p2.g, face.p2.b, 0.25)
                strokeWidth: 1
                fillColor: "transparent"
                PathAngleArc {
                    centerX: dial.width / 2
                    centerY: dial.height / 2
                    radiusX: dial.width / 2 - 14
                    radiusY: dial.height / 2 - 14
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }

        Repeater {
            model: 12
            delegate: Item {
                required property int index
                anchors.centerIn: parent
                width: dial.width
                height: dial.height
                rotation: index * 30
                readonly property bool styled: index % 3 === 0 && !!face.vis && face.vis.visual !== "original"
                VisualMark {
                    visible: parent.styled
                    visualCtx: face.vis
                    anchors { top: parent.top; topMargin: 6; horizontalCenter: parent.horizontalCenter }
                    width: Math.min(10, dial.width / 9); height: width
                    color: face.p1; secondary: face.p2
                }
                Rectangle {
                    visible: !parent.styled
                    anchors { top: parent.top; topMargin: 6; horizontalCenter: parent.horizontalCenter }
                    width: (index % 3 === 0) ? 2.5 : 1.4
                    height: (index % 3 === 0) ? 8 : 5
                    radius: 1
                    color: (index % 3 === 0) ? face.p1 : Qt.rgba(face.widgetInk.text.r, face.widgetInk.text.g, face.widgetInk.text.b, 0.45)
                }
            }
        }

        Rectangle {
            visible: dial.width >= 120
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: Math.round(dial.height * 0.19) }
            width: dtTxt.implicitWidth + 12; height: 18; radius: Theme.corner(4)
            color: face.bare ? "transparent" : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
            border.width: face.bare ? 0 : 1; border.color: Theme.outlineOf(face.p1, 0.45, ShellState.widgetLineless)
            Text { id: dtTxt; anchors.centerIn: parent; text: face.host ? face.host.dateNum : ""; color: face.widgetInk.text; font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeXs * (face.vis?.typeScale || 1)); weight: Font.Bold; features: Theme.fontFeatures } }
        }

        // Hour hand
        Item {
            anchors.centerIn: parent
            width: 4; height: dial.height * 0.56
            rotation: face.hrAngle
            Behavior on rotation { enabled: face.motionOn; RotationAnimation { duration: Theme.animMs(180); direction: RotationAnimation.Shortest } }
            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 4 }
                width: 3.5; height: parent.height * 0.48; radius: 1.75
                color: face.widgetInk.text
            }
        }

        // Minute hand
        Item {
            anchors.centerIn: parent
            width: 3; height: dial.height * 0.76
            rotation: face.mnAngle
            Behavior on rotation { enabled: face.motionOn; RotationAnimation { duration: Theme.animMs(180); direction: RotationAnimation.Shortest } }
            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 3 }
                width: 2.5; height: parent.height * 0.48; radius: 1.25
                color: face.p1
            }
        }

        // Orbital second hand + glowing tip
        Item {
            visible: face.motionOn
            anchors.centerIn: parent
            width: dial.width - 6; height: dial.height - 6
            rotation: face.scAngle
            Rectangle {
                anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
                width: 6; height: 6; radius: 3
                color: face.p2
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 8; height: 8; radius: 4
            color: face.p1
            border.width: 1.5; border.color: face.widgetInk.text
        }
    }
}
