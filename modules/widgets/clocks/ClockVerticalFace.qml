pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ClockVerticalFace — Tall side-edge pillar with stacked HH / MM and a vertical Matugen day-progress bar.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null

    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property int numPx: Math.round(Theme.sizeXl * Math.max(1.5, Math.min(3.8, Math.min(width * 0.42, height * 0.22) / Math.max(12, Theme.sizeXl))))

    RowLayout {
        anchors.fill: parent
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 4
            Layout.fillHeight: true
            radius: 2
            color: Qt.rgba(face.widgetInk.text.r, face.widgetInk.text.g, face.widgetInk.text.b, 0.1)
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.round(parent.height * (face.host ? face.host.dayProgress : 0.5))
                radius: 2
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: face.p1 }
                    GradientStop { position: 1.0; color: face.p2 }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Text {
                text: face.host ? face.host.dayShort : ""
                color: face.p2
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeSm; weight: Font.Bold; letterSpacing: 1.2 }
            }
            Item { Layout.fillHeight: true }
            Text {
                text: face.host ? face.host.hoursStr : "00"
                color: face.widgetInk.text
                font { family: Theme.fontDisplay; pixelSize: face.numPx; weight: Font.Black; features: Theme.fontFeatures }
            }
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.rgba(face.p1.r, face.p1.g, face.p1.b, 0.35)
            }
            Text {
                text: face.host ? face.host.minsStr : "00"
                color: face.p1
                font { family: Theme.fontDisplay; pixelSize: face.numPx; weight: Font.Black; features: Theme.fontFeatures }
            }
            Item { Layout.fillHeight: true }
            Text {
                visible: face.host && face.host.ampmStr !== ""
                text: face.host ? face.host.ampmStr : ""
                color: face.widgetInk.textSecondary
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeXs; weight: Font.Bold }
            }
            Text {
                text: face.host ? face.host.dateNum : ""
                color: face.widgetInk.textSecondary
                font { family: Theme.fontMono; pixelSize: Theme.sizeSm; weight: Font.Bold; features: Theme.fontFeatures }
            }
        }
    }
}
