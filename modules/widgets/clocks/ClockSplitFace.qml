pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ClockSplitFace — Twin chamfered split-flap mechanical clock tiles colored by Matugen tokens.
Item {
    id: face
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    property var host: null

    readonly property color p1: face.host ? face.host.accentPrimary : Theme.prismPrimary
    readonly property color p2: face.host ? face.host.accentSecondary : Theme.prismSecondary
    readonly property bool colonLit: face.host ? (face.host.secVal % 2 === 0 || Theme.reducedMotion) : true
    readonly property int digitPx: Math.round(Theme.sizeXl * Math.max(1.4, Math.min(3.2, Math.min(width * 0.14, height * 0.34) / Math.max(12, Theme.sizeXl))))

    component FlapTile: Rectangle {
        id: tile
        property string value: "00"
        property color tint: Theme.text
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 8
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.86)
        border.width: 1
        border.color: Qt.rgba(face.p1.r, face.p1.g, face.p1.b, 0.32)

        Text {
            anchors.centerIn: parent
            text: tile.value
            color: tile.tint
            font { family: Theme.fontDisplay; pixelSize: face.digitPx; weight: Font.Bold; features: Theme.fontFeatures }
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 1.5
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.78)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            FlapTile { value: face.host ? face.host.hoursStr : "00"; tint: Theme.text }

            Column {
                Layout.alignment: Qt.AlignVCenter
                spacing: 8
                opacity: face.colonLit ? 1.0 : 0.28
                Behavior on opacity { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(160) } }
                Rectangle { width: 5; height: 5; radius: 2.5; color: face.p1 }
                Rectangle { width: 5; height: 5; radius: 2.5; color: face.p2 }
            }

            FlapTile { value: face.host ? face.host.minsStr : "00"; tint: face.p1 }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: face.host ? face.host.dateStr : ""
                color: face.widgetInk.text
                font { family: Theme.fontMono; pixelSize: Theme.sizeSm; weight: Font.Bold; features: Theme.fontFeatures }
            }
            Text {
                visible: face.host && face.host.ampmStr !== ""
                text: face.host ? face.host.ampmStr : ""
                color: face.p1
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeXs; weight: Font.Bold }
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
