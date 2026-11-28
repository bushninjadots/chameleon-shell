pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components

PopupWindow {
    id: popup
    required property var owner
    readonly property var bar: owner.bar
    readonly property bool bottom: Boolean(bar?.isBottom)
    readonly property var player: MprisService.activePlayer
    readonly property real anchorMotion: bar?.notchDepth ?? 0
    implicitWidth: Math.max(100, Math.min(420, (bar?.width || 420) - 2 * (ShellState.bezelWidth + 6)))
    implicitHeight: content.implicitHeight + 24
    anchor.window: bar
    anchor.rect: { popup.anchorMotion; return owner.dockRect(implicitWidth) }
    anchor.edges: bottom ? Edges.Top : Edges.Bottom
    anchor.gravity: bottom ? Edges.Top : Edges.Bottom
    color: "transparent"
    visible: owner.showDeck && bar !== null
    onClosed: owner.close()

    HyprlandFocusGrab {
        windows: popup.bar ? [popup, popup.bar] : [popup]
        active: popup.visible && popup.owner.open
        onCleared: popup.owner.close()
    }

    component Readout: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
    AdaptiveContainer {
        id: deck
        anchors.fill: parent
        barId: popup.owner.barId
        moduleKey: popup.owner.moduleKey
        edge: popup.bottom ? "bottom" : "top"
        corners: popup.bottom ? ({ bl: { chamfer: 0, radius: 0 }, br: { chamfer: 0, radius: 0 } })
            : ({ tl: { chamfer: 0, radius: 0 }, tr: { chamfer: 0, radius: 0 } })
        focus: true
        Keys.onEscapePressed: popup.owner.close()
        property bool entered: false
        Component.onCompleted: Qt.callLater(() => { deck.entered = true; deck.forceActiveFocus() })
        opacity: entered && popup.owner.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(170); easing.type: Easing.OutCubic } }
        transform: Translate {
            y: deck.entered && popup.owner.open ? 0 : popup.bottom ? 5 : -5
            Behavior on y { NumberAnimation { duration: Theme.animMs(170); easing.type: Easing.OutCubic } }
        }

        ColumnLayout {
            id: content
            x: 12; y: 12; width: Math.max(1, deck.width - 24)
            spacing: 9
            RowLayout {
                Layout.fillWidth: true
                Readout { text: popup.player ? popup.player.identity : "Media"; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold }
                MediaButton {
                    visible: MprisService.players.length > 1
                    label: "Switch player · " + MprisService.players.length
                    hint: "Switch to the next media player"
                    onActivated: MprisService.cyclePlayer(1)
                }
                MediaButton { label: "×"; hint: "Close media player"; onActivated: popup.owner.close() }
            }
            Readout {
                visible: !MprisService.hasPlayer
                text: "Start playback in a media app to control it here."
                wrapMode: Text.Wrap; color: Theme.textSecondary
            }
            RowLayout {
                visible: MprisService.hasPlayer
                Layout.fillWidth: true; spacing: 10
                MediaArtwork {
                    Layout.preferredWidth: 72; Layout.preferredHeight: 72
                    source: MprisService.artUrl; playerName: popup.player?.identity || ""
                }
                ColumnLayout {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 5
                    Readout { text: MprisService.title; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold }
                    Readout { visible: text.length > 0; text: [MprisService.artist, MprisService.album].filter(Boolean).join(" · "); color: Theme.textSecondary }
                    ParametricSlider {
                        visible: MprisService.length > 0
                        enabled: MprisService.canSeek
                        Layout.fillWidth: true; Layout.minimumWidth: 0
                        label: "Seek"; showHeader: false; wheelRequiresControl: true
                        to: Math.max(1, MprisService.length); step: 1; value: MprisService.position
                        onMoved: value => MprisService.seekTo(value)
                    }
                    Readout {
                        text: MprisService.length > 0 ? MprisService.clock(MprisService.position) + " / " + MprisService.clock(MprisService.length)
                            : popup.player?.positionSupported ? MprisService.clock(MprisService.position) + " elapsed" : ""
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                    }
                }
                ColumnLayout {
                    visible: deck.width >= 360
                    Layout.preferredWidth: 72
                    MediaRotor { Layout.alignment: Qt.AlignHCenter; width: 32; height: 32; playing: MprisService.playing; visible: MprisService.hasPlayer }
                    SpectrumVis {
                        Layout.fillWidth: true; Layout.preferredHeight: 24
                        wanted: popup.visible && popup.owner.open && MprisService.playing && !Theme.reducedMotion
                    }
                }
            }
            Flow {
                visible: MprisService.hasPlayer
                Layout.fillWidth: true; spacing: 4
                MediaButton { label: "Previous"; enabled: Boolean(popup.player?.canGoPrevious); onActivated: MprisService.previous() }
                MediaButton { label: MprisService.playing ? "Pause" : "Play"; enabled: Boolean(popup.player?.canTogglePlaying); onActivated: MprisService.togglePlay() }
                MediaButton { label: "Next"; enabled: Boolean(popup.player?.canGoNext); onActivated: MprisService.next() }
                MediaButton { visible: Boolean(popup.player?.shuffleSupported && popup.player?.canControl); label: "Shuffle"; selected: MprisService.shuffle; onActivated: MprisService.toggleShuffle() }
                MediaButton {
                    visible: Boolean(popup.player?.loopSupported && popup.player?.canControl)
                    label: MprisService.loopStatus === MprisLoopState.Track ? "Repeat track" : MprisService.loopStatus === MprisLoopState.Playlist ? "Repeat all" : "Repeat off"
                    selected: MprisService.loopStatus !== MprisLoopState.None
                    onActivated: MprisService.cycleLoop()
                }
            }
            RowLayout {
                visible: AudioService.sink !== null && AudioService.sink !== undefined
                Layout.fillWidth: true; spacing: 5
                Readout {
                    text: (AudioService.sink ? AudioService.sinkLabel(AudioService.sink) : "Output")
                        + " · " + Math.round(AudioService.volume * 100) + "%"
                    color: Theme.textSecondary
                }
                MediaButton {
                    label: AudioService.muted ? "Unmute" : "Mute"
                    onActivated: AudioService.toggleMute()
                }
                MediaButton {
                    visible: AudioService.sinks.length > 1
                    label: "Switch output"
                    onActivated: {
                        const sinks = AudioService.sinks
                        AudioService.setDefaultSink(sinks[(sinks.indexOf(AudioService.sink) + 1) % sinks.length])
                    }
                }
            }
        }
    }
}
