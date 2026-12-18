pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../../../components"

// ClockDotMatrixFace — Glowing 5x7 dot-matrix clock & Matugen day-progress meter.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null

    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property string dmStr: face.host ? (face.host.hoursStr + ":" + face.host.minsStr) : "00:00"
    readonly property real dotPx: Math.max(2.4, Math.min(7.0, Math.min(width / 42, height / 16)))

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 8

        DotMatrixText {
            Layout.alignment: Qt.AlignHCenter
            text: face.dmStr
            dot: face.dotPx
            gap: Math.max(1.2, face.dotPx * 0.48)
            ghost: true
            round: true
            onColor: face.p1
            sepColor: face.p2
            offColor: Qt.rgba(face.widgetInk.text.r, face.widgetInk.text.g, face.widgetInk.text.b, 0.08)
        }

        Rectangle {
            Layout.fillWidth: true
            height: 4; radius: 2
            color: Qt.rgba(face.widgetInk.text.r, face.widgetInk.text.g, face.widgetInk.text.b, 0.1)
            Rectangle {
                width: Math.round(parent.width * (face.host ? face.host.dayProgress : 0.5))
                height: parent.height; radius: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: face.p2 }
                    GradientStop { position: 1.0; color: face.p1 }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: face.host ? (face.host.dateStr + (face.host.ampmStr ? " · " + face.host.ampmStr : "")) : ""
                color: face.widgetInk.text
                font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold; features: Theme.fontFeatures }
            }
            Item { Layout.fillWidth: true }
            Text {
                text: face.host ? face.host.battText : ""
                color: face.widgetInk.muted
                font { family: Theme.fontMono; pixelSize: Theme.sizeXs; features: Theme.fontFeatures }
            }
        }
    }
}
