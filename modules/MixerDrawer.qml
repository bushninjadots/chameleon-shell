pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components

// MixerDrawer — master PipeWire volume, per-app audio stream sliders, and output device picker.
// Inherits geometry from the bar's AdaptiveContainer; closes on outside click via bar.mixerOpen = false.
PopupWindow {
    id: pop

    required property var bar
    readonly property real gap: 12
    readonly property bool cockpit: (ShellState.bar(bar.barId).shape || "") === "notch"
    readonly property string fault: !AudioService.sink ? "[!] AUDIO // NO PIPEWIRE OUTPUT SINK" : ""

    implicitWidth: 440
    implicitHeight: Math.min(620, box.height + gap)
    color: "transparent"
    visible: true
    anchor.window: bar
    anchor.rect.x: Math.max(16, bar.width - implicitWidth - 24)
    anchor.rect.y: bar.implicitHeight - 4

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
        font.letterSpacing: 0.7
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

    // 2px vermilion connector from bar to drawer
    Rectangle {
        x: Math.max(24, pop.width - 72)
        y: 0
        width: 2
        height: pop.gap
        color: Theme.signal
    }

    AdaptiveContainer {
        id: box
        barId: pop.bar.barId
        y: pop.gap
        width: pop.width
        height: Math.min(600, col.implicitHeight + 36)
        chamfer: pop.cockpit ? 14 : 0
        borderMode: pop.cockpit ? "double-bevel" : "hairline"

        ColumnLayout {
            id: col
            x: 18; y: 18
            width: parent.width - 36
            spacing: 12

            // ── Header ──────────────────────────────────────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: pop.cockpit ? "AUDIO.MIX // PIPEWIRE MATRIX" : "AUDIO MIXER"
                    font.pixelSize: pop.cockpit ? Theme.sizeSm : Theme.sizeMd
                }
                Item { Layout.fillWidth: true }
                Label {
                    text: AudioService.muted ? "OUT // MUTED" : ("OUT // " + Math.round(AudioService.volume * 100) + "%")
                    color: AudioService.muted ? Theme.muted : Theme.nominal
                    font.pixelSize: Theme.sizeXs
                }
            }
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

            // ── Master Volume + Mute Toggle ─────────────────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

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
                    offText: "MUTE"
                    checked: !AudioService.muted
                    onToggled: () => AudioService.toggleMute()
                }
            }

            // ── Per-App Playback Streams ────────────────────────────────────────────────────────────
            SectionHeader {
                title: "01 // APPLICATION STREAMS"
                meta: AudioService.streams.length + " ACTIVE"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: AudioService.streams.length > 0
                              ? Math.min(240, streamsCol.implicitHeight + 12)
                              : 38

                Rectangle {
                    anchors.fill: parent
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.hairline
                }

                CornerBrackets {
                    visible: pop.cockpit
                    anchors.fill: parent
                    bracketSize: 6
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
                    anchors.margins: 6
                    contentHeight: streamsCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: streamsCol
                        width: parent.width
                        spacing: 8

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
                                height: streamInner.implicitHeight + 14
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.hairline

                                ColumnLayout {
                                    id: streamInner
                                    x: 10; y: 7
                                    width: parent.width - 20
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Image {
                                            visible: streamCard.iconPath.length > 0 && status === Image.Ready
                                            source: streamCard.iconPath
                                            sourceSize: Qt.size(16, 16)
                                            width: 16; height: 16
                                            smooth: true
                                        }

                                        Column {
                                            Layout.fillWidth: true
                                            spacing: 1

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
                                            offText: "MUTE"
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

            // ── Default Output Device Picker ────────────────────────────────────────────────────────
            SectionHeader {
                title: "02 // OUTPUT DEVICES"
                meta: AudioService.sinks.length + " SINKS"
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: AudioService.sinks.length > 0
                              ? Math.min(136, sinksCol.implicitHeight + 8)
                              : 34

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
                    anchors.margins: 4
                    contentHeight: sinksCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: sinksCol
                        width: parent.width
                        spacing: 3

                        Repeater {
                            model: AudioService.sinks

                            Rectangle {
                                id: sinkRow
                                required property var modelData
                                readonly property bool isDefault: AudioService.sink && modelData && AudioService.sink.id === modelData.id
                                width: sinksCol.width
                                height: 28
                                color: isDefault
                                     ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08)
                                     : (sinkMouse.containsMouse ? Theme.surface : "transparent")
                                border.width: isDefault ? 1 : 0
                                border.color: Theme.nominal

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Rectangle {
                                        width: 6; height: 6; radius: 3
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
                                        text: sinkRow.isDefault ? "DEFAULT" : "SELECT"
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

            // ── Amber Fault Banner (ONLY on real fault — amber + stripes + [!]) ─────────────────────
            Rectangle {
                visible: pop.fault.length > 0
                Layout.fillWidth: true
                implicitHeight: 28
                color: "transparent"
                border.width: 1
                border.color: Theme.warning

                HazardBar {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 56
                    height: 10
                    variant: "warning"
                }

                Label {
                    x: 72
                    width: parent.width - 80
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
