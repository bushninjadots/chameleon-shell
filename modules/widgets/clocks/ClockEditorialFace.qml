pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ClockEditorialFace — Giant wallpaper-poster typography with Matugen duotone gradient & legibility pill.
Item {
    id: face
    property var host: null

    readonly property bool stacked: height >= width * 0.48
    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property int bigPx: Math.round(Theme.sizeXl * Math.max(1.5, Math.min(4.6, (stacked ? height * 0.34 : height * 0.52) / Math.max(12, Theme.sizeXl))))

    Rectangle {
        visible: face.host ? face.host.isFrameless : false
        anchors.fill: parent
        anchors.margins: -4
        radius: 12
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.38) }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.62) }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 4

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: face.stacked ? (hhT.implicitHeight + mmT.implicitHeight - 10) : wideRow.implicitHeight

            Column {
                visible: face.stacked
                anchors.centerIn: parent
                spacing: -8
                Text {
                    id: hhT
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: face.host ? face.host.hoursStr : "00"
                    color: Theme.text
                    font { family: Theme.fontDisplay; pixelSize: face.bigPx; weight: Font.Black; features: Theme.fontFeatures; letterSpacing: -1.5 }
                }
                Text {
                    id: mmT
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: face.host ? face.host.minsStr : "00"
                    color: face.p1
                    font { family: Theme.fontDisplay; pixelSize: face.bigPx; weight: Font.Black; features: Theme.fontFeatures; letterSpacing: -1.5 }
                }
            }

            Row {
                id: wideRow
                visible: !face.stacked
                anchors.centerIn: parent
                spacing: 4
                Text { text: face.host ? face.host.hoursStr : "00"; color: Theme.text; font { family: Theme.fontDisplay; pixelSize: face.bigPx; weight: Font.Black; features: Theme.fontFeatures } }
                Text { text: ":"; color: face.p2; font { family: Theme.fontDisplay; pixelSize: face.bigPx; weight: Font.Bold } }
                Text { text: face.host ? face.host.minsStr : "00"; color: face.p1; font { family: Theme.fontDisplay; pixelSize: face.bigPx; weight: Font.Black; features: Theme.fontFeatures } }
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: Math.min(parent.width * 0.72, 160)
            height: 2
            radius: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: face.p1 }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8
            Text {
                text: face.host ? face.host.dateStr : ""
                color: Theme.text
                font { family: Theme.fontMono; pixelSize: Theme.sizeSm; weight: Font.Bold; features: Theme.fontFeatures; letterSpacing: 1.0 }
            }
            Text {
                visible: face.host && face.host.ampmStr !== ""
                text: face.host ? face.host.ampmStr : ""
                color: face.p2
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeSm; weight: Font.Bold }
            }
        }
    }
}
