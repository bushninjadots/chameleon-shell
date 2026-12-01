pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// MediaCard — MPRIS album art, track/artist, transport controls, and live 32-bin SpectrumVis.
ColumnLayout {
    id: root
    required property var panel
    readonly property alias mediaRow: mediaRow

    spacing: 6

    RowLayout {
        id: mediaRow
        spacing: 8
        Layout.fillWidth: true

        Rectangle {
            radius: 4
            color: Theme.surface
            border.width: 1; border.color: Theme.hairline
            clip: true
            Layout.preferredWidth: 36; Layout.preferredHeight: 36

            Image {
                id: artImg
                anchors.fill: parent
                source: MprisService.hasPlayer ? MprisService.artUrl : ""
                visible: status === Image.Ready
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(48, 48)
            }
            LineIcon {
                anchors.centerIn: parent
                visible: artImg.status !== Image.Ready
                name: "note"
                width: 14; height: 14
                color: MprisService.hasPlayer ? Theme.signal : Theme.muted
            }
        }

        ColumnLayout {
            spacing: 1
            Layout.fillWidth: true
            BentoLabel {
                text: MprisService.hasPlayer ? MprisService.title.toUpperCase() : "NOTHING PLAYING"
                font.pixelSize: Theme.sizeSm
                color: MprisService.hasPlayer ? Theme.text : Theme.textSecondary
                Layout.fillWidth: true
            }
            BentoLabel {
                text: MprisService.hasPlayer ? (MprisService.artist || "MPRIS ACTIVE") : "AUDIO SPECTRUM IDLE"
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Medium
                Layout.fillWidth: true
            }
        }

        Row {
            spacing: 8
            opacity: MprisService.hasPlayer ? 1.0 : 0.45
            Repeater {
                model: [
                    { t: "⏮", a: "previous", n: qsTr("Previous"), capability: "canGoPrevious" },
                    { t: "⏯", a: "togglePlay", n: qsTr("Play or pause"), capability: "canTogglePlaying" },
                    { t: "⏭", a: "next", n: qsTr("Next"), capability: "canGoNext" }
                ]
                BentoLabel {
                    id: tb
                    required property var modelData
                    text: tb.modelData.t
                    font.pixelSize: Theme.sizeMd
                    color: tbHit.containsMouse ? Theme.text : Theme.textSecondary
                    PanelAction {
                        id: tbHit
                        anchors.fill: parent; anchors.margins: -4
                        enabled: !!MprisService.activePlayer?.[tb.modelData.capability]
                        hoverEnabled: true
                        label: tb.modelData.n
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onActivated: MprisService[tb.modelData.a]()
                    }
                }
            }
        }
    }

    SpectrumVis {
        id: vis
        implicitHeight: 44
        visible: MprisService.playing
        wanted: root.visible && root.panel.visible && MprisService.playing
        Layout.fillWidth: true
    }
}
