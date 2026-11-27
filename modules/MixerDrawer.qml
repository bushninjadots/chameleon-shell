pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components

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

    component Label: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.5
    }

    component SectionHeader: RowLayout {
        id: sh
        property string title: ""
        property string meta: ""
        Layout.fillWidth: true
        Label { text: sh.title; color: Theme.signal; font.pixelSize: Theme.sizeXs }
        Item { Layout.fillWidth: true }
        Label { visible: sh.meta.length > 0; text: sh.meta; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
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
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: Math.min(520, col.implicitHeight + 24)
        chamfer: pop.cockpit ? 10 : 0
        borderMode: pop.cockpit ? "double-bevel" : "hairline"

        ColumnLayout {
            id: col
            x: 12; y: 12
            width: parent.width - 24
            spacing: 7

            // Header
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: pop.cockpit ? "AUDIO.MIX // PIPEWIRE" : "AUDIO MIXER"
                    font.pixelSize: Theme.sizeMd
                }
                Item { Layout.fillWidth: true }
                Label {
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

                ParametricSlider {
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
                    Layout.alignment: Qt.AlignBottom
                    label: "OUT"
                    onText: "ON"
                    offText: "MUT"
                    checked: !AudioService.muted
                    onToggled: () => AudioService.toggleMute()
                }
            }

            // Per-app playback streams
            SectionHeader {
                title: "01 // APP STREAMS"
                meta: AudioService.streams.length + " ACTIVE"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: AudioService.streams.length > 0
                              ? Math.min(196, streamsCol.implicitHeight + 8)
                              : 30

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                CornerBrackets {
                    visible: pop.cockpit
                    anchors.fill: parent
                    bracketSize: 5
                    strokeWidth: 1
                    chamfer: 0
                }

                Label {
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
                        spacing: 5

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
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.hairline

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
                                            width: 14; height: 14
                                            smooth: true
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            Label {
                                                width: parent.width
                                                elide: Text.ElideRight
                                                text: streamCard.appName.toUpperCase()
                                                color: streamCard.isMuted ? Theme.muted : Theme.text
                                                font.pixelSize: Theme.sizeSm
                                            }

                                            Label {
                                                visible: streamCard.mediaTitle.length > 0
                                                width: parent.width
                                                elide: Text.ElideRight
                                                text: streamCard.mediaTitle
                                                color: Theme.muted
                                                font.pixelSize: Theme.sizeXs
                                                font.weight: Font.Medium
                                            }
                                        }

                                        TacticalToggle {
                                            label: ""
                                            onText: "ON"
                                            offText: "MUT"
                                            checked: !streamCard.isMuted
                                            onToggled: () => AudioService.toggleNodeMute(streamCard.modelData)
                                        }
                                    }

                                    ParametricSlider {
                                        Layout.fillWidth: true
                                        label: ""
                                        showHeader: false
                                        value: streamCard.vol
                                        from: 0
                                        to: 1
                                        step: 0.01
                                        unit: "%"
                                        displayScale: 100
                                        striped: pop.cockpit
                                        opacity: streamCard.isMuted ? 0.45 : 1.0
                                        onMoved: (v) => AudioService.setNodeVolume(streamCard.modelData, v)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Default output device picker
            SectionHeader {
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

                Label {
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

                                    Label {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: AudioService.sinkLabel(sinkRow.modelData)
                                        color: sinkRow.isDefault ? Theme.nominal : Theme.text
                                        font.weight: sinkRow.isDefault ? Font.Bold : Font.Medium
                                    }

                                    Label {
                                        text: sinkRow.isDefault ? "DEFAULT" : "USE"
                                        color: sinkRow.isDefault ? Theme.nominal : Theme.muted
                                        font.pixelSize: Theme.sizeXs
                                    }
                                }

                                MouseArea {
                                    id: sinkMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AudioService.setDefaultSink(sinkRow.modelData)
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

                Label {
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
