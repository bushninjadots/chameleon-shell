pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.mixer

// MixerDrawer — compact PipeWire master volume, per-app stream sliders, and output device picker (<= 360px).
// Inherits geometry from the bar's AdaptiveContainer; closes via bar.mixerOpen = false.
PopupWindow {
    id: pop

    required property var bar
    readonly property real gap: 8
    readonly property bool cockpit: (ShellState.bar(bar.barId).shape || "") === "notch"
    readonly property string fault: !AudioService.sink ? "[!] AUDIO // NO PIPEWIRE OUTPUT SINK" : ""

    implicitWidth: 360
    implicitHeight: Math.min(540, box.height + gap)
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: Math.round(Math.max(12, bar.width - implicitWidth - 16))
    anchor.rect.y: Math.round(bar.implicitHeight - 2)

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible
        onCleared: pop.bar.mixerOpen = false
    }

    // 1px vermilion connector
    Rectangle {
        x: Math.round(Math.max(20, pop.width - 56))
        y: 0
        width: 1
        height: pop.gap
        color: Theme.signal
    }

    AdaptiveContainer {
        id: box
        chassisProfile: "panel"
        focus: true
        Keys.onEscapePressed: pop.bar.mixerOpen = false
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: Math.min(520, col.implicitHeight + 24)
        radius: Math.min(inh("cornerRadius", 8), 8)
        chamfer: Math.min(inh("chamferSize", 0), 18)

        ColumnLayout {
            id: col
            x: 12; y: 12
            width: parent.width - 24
            spacing: 7

            // Header
            RowLayout {
                Layout.fillWidth: true
                MixerLabel {
                    text: pop.cockpit ? "AUDIO.MIX // PIPEWIRE" : "AUDIO MIXER"
                    font.pixelSize: Theme.sizeMd
                }
                Item { Layout.fillWidth: true }
                MixerLabel {
                    text: AudioService.muted ? "OUT // MUTED" : ("OUT // " + Math.round(AudioService.volume * 100) + "%")
                    color: AudioService.muted ? Theme.muted : Theme.nominal
                    font.pixelSize: Theme.sizeXs
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // Master volume + mute toggle
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ParametricSlider { settingsRow: true
                    Layout.fillWidth: true
                    label: "VOL // MASTER"
                    value: AudioService.volume
                    from: 0
                    to: 1
                    step: 0.01
                    unit: "%"
                    displayScale: 100
                    striped: pop.cockpit
                    onMoved: (v) => AudioService.setVolume(v)
                }

                TacticalToggle {
                    settingsRow: true
                    Layout.alignment: Qt.AlignBottom
                    label: "OUT"
                    labelOff: "MUT"
                    checked: !AudioService.muted
                    onToggled: () => AudioService.toggleMute()
                }
            }

            // Per-app playback streams
            MixerSectionHeader {
                title: "01 // APP STREAMS"
                meta: AudioService.streams.length + " ACTIVE"
            }

            MixerStreamList { drawer: pop }

            // Default output device picker
            MixerSectionHeader {
                title: "02 // OUTPUTS"
                meta: AudioService.sinks.length + " SINKS"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: AudioService.sinks.length > 0
                              ? Math.min(108, sinksCol.implicitHeight + 6)
                              : 28

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                MixerLabel {
                    visible: AudioService.sinks.length === 0
                    anchors.centerIn: parent
                    text: "NO OUTPUT DEVICES"
                    color: Theme.muted
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Medium
                }

                Flickable {
                    visible: AudioService.sinks.length > 0
                    anchors.fill: parent
                    anchors.margins: 3
                    contentHeight: sinksCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: sinksCol
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: AudioService.sinks

                            Rectangle {
                                id: sinkRow
                                required property var modelData
                                readonly property bool isDefault: AudioService.sink && modelData && AudioService.sink.id === modelData.id
                                width: sinksCol.width
                                height: 24
                                color: isDefault
                                     ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                                     : (sinkMouse.containsMouse ? Theme.surface : "transparent")
                                border.width: isDefault ? 1 : 0
                                border.color: Theme.nominal

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 6

                                    Rectangle {
                                        width: 5; height: 5; radius: 2
                                        color: sinkRow.isDefault ? Theme.nominal : Theme.elevated
                                    }

                                    MixerLabel {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: AudioService.sinkLabel(sinkRow.modelData)
                                        color: sinkRow.isDefault ? Theme.nominal : Theme.text
                                        font.weight: sinkRow.isDefault ? Font.Bold : Font.Medium
                                    }

                                    MixerLabel {
                                        text: sinkRow.isDefault ? "DEFAULT" : "USE"
                                        color: sinkRow.isDefault ? Theme.nominal : Theme.textSecondary
                                        font.pixelSize: Theme.sizeXs
                                    }
                                }

                                PanelAction {
                                    label: qsTr("Select output device")
                                    id: sinkMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onActivated: AudioService.setDefaultSink(sinkRow.modelData)
                                }
                            }
                        }
                    }
                }
            }

            // Amber fault banner (only on real fault)
            Rectangle {
                visible: pop.fault.length > 0
                Layout.fillWidth: true
                implicitHeight: 22
                color: "transparent"
                border.width: 1
                border.color: Theme.warning

                HazardBar {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40
                    height: 8
                    variant: "warning"
                }

                MixerLabel {
                    x: 52
                    width: parent.width - 58
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: pop.fault
                    color: Theme.warning
                    font.pixelSize: Theme.sizeXs
                }
            }
        }
    }
}
