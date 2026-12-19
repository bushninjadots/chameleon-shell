pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ClockEditorialFace — Giant wallpaper-poster typography with Matugen duotone gradient.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null
    readonly property QtObject vis: host ? host.widgetVisual : null

    readonly property bool stacked: height >= 100 && height >= width * 0.48
    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property real ts: vis ? vis.typeScale : 1   // typeScale; the caps below keep scaled numerals inside the face
    readonly property int bigPx: Math.max(Theme.sizeMd, Math.floor(Math.min(
        Theme.sizeXl * 4.6, (height - 28) / (stacked ? 2.6 : 1.4),
        (width - 18) / (stacked ? 1.4 : 3.2), height * (stacked ? 0.34 : 0.52) * ts)))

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
                WidgetGlyph {
                    id: hhT
                    anchors.horizontalCenter: parent.horizontalCenter
                    visualCtx: face.vis
                    text: face.host ? face.host.hoursStr : "00"
                    color: face.widgetInk.text
                    pixelSize: face.bigPx; letterSpacing: -1.5
                }
                WidgetGlyph {
                    id: mmT
                    anchors.horizontalCenter: parent.horizontalCenter
                    visualCtx: face.vis
                    text: face.host ? face.host.minsStr : "00"
                    color: face.p1
                    pixelSize: face.bigPx; letterSpacing: -1.5
                }
            }

            Row {
                id: wideRow
                visible: !face.stacked
                anchors.centerIn: parent
                spacing: 4
                WidgetGlyph { visualCtx: face.vis; text: face.host ? face.host.hoursStr : "00"; color: face.widgetInk.text; pixelSize: face.bigPx }
                WidgetGlyph { visualCtx: face.vis; text: ":"; color: face.p2; pixelSize: face.bigPx; weight: Font.Bold }
                WidgetGlyph { visualCtx: face.vis; text: face.host ? face.host.minsStr : "00"; color: face.p1; pixelSize: face.bigPx }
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
                color: face.widgetInk.text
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
