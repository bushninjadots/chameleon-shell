pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

Item {
    id: streamList
    required property var drawer
    Layout.fillWidth: true
    implicitHeight: AudioService.streams.length > 0
                  ? Math.min(196, streamsCol.implicitHeight + 8)
                  : 30

    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(7)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.52)
        border.width: 1
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
    }

    MixerLabel {
        visible: AudioService.streams.length === 0
        anchors.centerIn: parent
        text: "NO ACTIVE PLAYBACK STREAMS"
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
    }

    Flickable {
        visible: AudioService.streams.length > 0
        anchors.fill: parent
        anchors.margins: 4
        contentHeight: streamsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: streamsCol
            width: parent.width
            spacing: 4

            Repeater {
                model: AudioService.streams

                Rectangle {
                    id: streamCard
                    required property var modelData
                    readonly property string appName: AudioService.streamLabel(modelData)
                    readonly property string mediaTitle: AudioService.streamMedia(modelData)
                    readonly property string iconPath: {
                        const ic = AudioService.streamIcon(modelData)
                        return ic ? Quickshell.iconPath(ic, true) : ""
                    }
                    readonly property real vol: modelData && modelData.audio && !isNaN(modelData.audio.volume)
                                              ? Math.max(0, Math.min(1, modelData.audio.volume)) : 0
                    readonly property bool isMuted: modelData && modelData.audio ? Boolean(modelData.audio.muted) : false

                    width: streamsCol.width
                    height: streamInner.implicitHeight + 10
                    radius: Theme.corner(6)
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.58)
                    border.width: 1
                    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)

                    ColumnLayout {
                        id: streamInner
                        x: 7; y: 5
                        width: parent.width - 14
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Image {
                                visible: streamCard.iconPath.length > 0 && status === Image.Ready
                                source: streamCard.iconPath
                                sourceSize: Qt.size(14, 14)
                                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                                smooth: true
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 0

                                MixerLabel {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: streamCard.appName.toUpperCase()
                                    color: streamCard.isMuted ? Theme.muted : Theme.text
                                    font.pixelSize: Theme.sizeSm
                                }

                                MixerLabel {
                                    visible: streamCard.mediaTitle.length > 0
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: streamCard.mediaTitle
                                    color: Theme.muted
                                    font.pixelSize: Theme.sizeXs
                                    font.weight: Font.Medium
                                }
                            }

                            TacticalToggle { settingsRow: true
                                label: ""
                                labelOff: "MUT"
                                Accessible.name: streamCard.isMuted
                                                 ? qsTr("Unmute %1").arg(streamCard.appName)
                                                 : qsTr("Mute %1").arg(streamCard.appName)
                                checked: !streamCard.isMuted
                                onToggled: () => AudioService.toggleNodeMute(streamCard.modelData)
                            }
                        }

                        ParametricSlider { settingsRow: true
                            Layout.fillWidth: true
                            label: ""
                            Accessible.name: qsTr("Volume for %1").arg(streamCard.appName)
                            showHeader: false
                            value: streamCard.vol
                            from: 0
                            to: 1
                            step: 0.01
                            unit: "%"
                            displayScale: 100
                            striped: streamList.drawer.cockpit
                            opacity: streamCard.isMuted ? 0.45 : 1.0
                            onDraggingChanged: if (streamList.drawer && streamList.drawer.noteDragging) streamList.drawer.noteDragging(dragging)
                            onMoved: (v) => AudioService.setNodeVolume(streamCard.modelData, v)
                        }
                    }
                }
            }
        }
    }
}
