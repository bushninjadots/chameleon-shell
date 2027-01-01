pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.services
import qs.components
import qs.modules.bento

ColumnLayout {
    id: root
    required property var panel
    readonly property alias mediaRow: mediaRow
    readonly property var player: MprisService.activePlayer
    readonly property bool loaded: MprisService.hasPlayer
    readonly property bool playing: MprisService.playing
    property bool page: false                // a page of its own (BentoViews), which is there only while it shows, not a card of the grid
    readonly property bool cardLive: root.visible && (root.page || !root.panel.boxItem || !root.panel.boxItem.monolithActive)
    readonly property bool busy: seek.scrubbing
    readonly property bool shuffleSupported: !!(player?.canControl && player?.shuffleSupported)
    readonly property bool repeatSupported: !!(player?.canControl && player?.loopSupported)
    readonly property string trackKey: JSON.stringify([
        player?.dbusName, player?.uniqueId, String(player?.metadata?.["mpris:trackid"] ?? ""),
        MprisService.title, MprisService.artist, MprisService.length
    ])

    spacing: 6

    function playerName(item) {
        return item?.identity || item?.desktopEntry || qsTr("Media player")
    }

    function playbackLabel() {
        if (!loaded) return qsTr("Media")
        const name = playerName(player)
        if (playing) return qsTr("Playing · %1").arg(name)
        if (player?.playbackState === MprisPlaybackState.Stopped) return qsTr("Stopped · %1").arg(name)
        return qsTr("Paused · %1").arg(name)
    }

    RowLayout {
        id: mediaRow
        spacing: 8
        Layout.fillWidth: true

        Rectangle {
            visible: root.panel.inkCover !== true
            radius: Theme.corner(8)
            color: Theme.base
            border.width: 1
            border.color: root.playing ? Theme.signal : Theme.outline
            clip: true
            Layout.preferredWidth: root.loaded ? 56 : 36
            Layout.preferredHeight: Layout.preferredWidth

            Image {
                id: cover
                anchors.fill: parent
                anchors.margins: 1
                source: root.loaded ? MprisService.artUrl : ""
                visible: status === Image.Ready
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(160, 160)
            }
            LineIcon {
                anchors.centerIn: parent
                visible: cover.status !== Image.Ready
                name: "note"
                width: 14
                height: 14
                color: Theme.textSecondary
            }
        }

        ColumnLayout {
            spacing: 2
            Layout.fillWidth: true
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Rectangle {
                    visible: root.loaded
                    Layout.preferredWidth: 5
                    Layout.preferredHeight: 5
                    radius: 2.5
                    color: root.playing ? Theme.nominal : Theme.muted
                }
                BentoLabel {
                    text: root.playbackLabel()
                    color: root.playing ? Theme.nominal : Theme.textSecondary
                    font.pixelSize: Theme.sizeRead
                    Layout.fillWidth: true
                }
                BentoPillChip {
                    iconName: "region"
                    compact: true
                    label: qsTr("Open the music player")
                    onActivated: { root.panel.requestClose(); Ui.musicOpen = true }
                }
            }
            BentoLabel {
                text: root.loaded ? MprisService.title : qsTr("Nothing playing")
                font.pixelSize: Theme.sizeLg
                font.weight: Font.DemiBold
                maximumLineCount: 2
                wrapMode: Text.Wrap
                Layout.minimumWidth: 0
                Layout.fillWidth: true
            }
            BentoLabel {
                visible: root.loaded
                text: [MprisService.artist, MprisService.album].filter(Boolean).join(" · ") || root.playerName(root.player)
                font.pixelSize: Theme.sizeRead
                font.weight: Font.Medium
                color: Theme.textSecondary
                Layout.minimumWidth: 0
                Layout.fillWidth: true
            }
        }
    }

    RowLayout {
        visible: root.loaded && MprisService.length > 0
        Layout.fillWidth: true
        spacing: 4
        BentoLabel {
            text: seek.formatTime(seek.displayPosition)
            font.pixelSize: Theme.sizeMd
            color: Theme.textSecondary
            Layout.minimumWidth: durationText.implicitWidth
        }
        BentoMediaSeek {
            id: seek
            Layout.fillWidth: true
            Layout.minimumWidth: 24
            trackKey: root.trackKey
            position: MprisService.position
            duration: MprisService.length
            seekable: MprisService.canSeek && duration > 0
            onSeekRequested: seconds => MprisService.seekTo(seconds)
        }
        BentoLabel {
            id: durationText
            text: seek.formatTime(MprisService.length)
            font.pixelSize: Theme.sizeMd
            color: Theme.textSecondary
        }
    }

    RowLayout {
        visible: root.loaded
        Layout.fillWidth: true
        spacing: 6
        BentoMediaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            iconName: "prev"
            label: qsTr("Previous")
            actionName: qsTr("Previous track")
            enabled: !!root.player?.canGoPrevious
            onActivated: { if (root.panel?.boxItem?.burstAt) root.panel.boxItem.burstAt(playBtn, 26); MprisService.previous() }
        }
        BentoMediaButton {
            id: playBtn
            Layout.fillWidth: true
            Layout.minimumWidth: 74
            primary: true
            iconName: root.playing ? "pause" : "play"
            label: root.playing ? qsTr("Pause") : qsTr("Play")
            actionName: root.playing ? qsTr("Pause") : qsTr("Play")
            enabled: !!root.player?.canTogglePlaying
            onActivated: { if (root.panel?.boxItem?.burstAt) root.panel.boxItem.burstAt(playBtn, 40); MprisService.togglePlay() }
        }
        BentoMediaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            iconName: "next"
            label: qsTr("Next")
            actionName: qsTr("Next track")
            enabled: !!root.player?.canGoNext
            onActivated: { if (root.panel?.boxItem?.burstAt) root.panel.boxItem.burstAt(playBtn, 26); MprisService.next() }
        }
    }

    RowLayout {
        visible: root.loaded
        Layout.fillWidth: true
        spacing: 4
        BentoMediaButton {
            visible: MprisService.canSeek
            Layout.fillWidth: true
            label: qsTr("−10s")
            actionName: qsTr("Back ten seconds")
            onActivated: MprisService.seek(-10)
        }
        BentoMediaButton {
            visible: root.shuffleSupported
            Layout.preferredWidth: 32
            iconName: "shuffle"
            label: qsTr("Shuffle")
            actionName: qsTr("Toggle shuffle")
            checkable: true
            selected: MprisService.shuffle
            onActivated: { if (root.panel?.boxItem?.burstAt) root.panel.boxItem.burstAt(playBtn, 24); MprisService.toggleShuffle() }
        }
        BentoMediaButton {
            visible: root.repeatSupported
            Layout.preferredWidth: 32
            iconName: MprisService.loopStatus === MprisLoopState.Track ? "repeatOne" : "repeat"
            label: MprisService.loopStatus === MprisLoopState.Track ? qsTr("Repeat one")
                : MprisService.loopStatus === MprisLoopState.Playlist ? qsTr("Repeat all") : qsTr("Repeat")
            actionName: qsTr("Change repeat mode. %1").arg(label)
            selected: MprisService.loopStatus !== MprisLoopState.None
            onActivated: { if (root.panel?.boxItem?.burstAt) root.panel.boxItem.burstAt(playBtn, 24); MprisService.cycleLoop() }
        }
        BentoMediaButton {
            visible: MprisService.canSeek
            Layout.fillWidth: true
            label: qsTr("+10s")
            actionName: qsTr("Forward ten seconds")
            onActivated: MprisService.seek(10)
        }
        BentoMediaButton {
            Layout.preferredWidth: 54
            Layout.fillWidth: false
            label: qsTr("Lyrics")
            actionName: ControlCenterService.showLyrics ? qsTr("Hide lyrics") : qsTr("Show lyrics")
            checkable: true
            selected: ControlCenterService.showLyrics
            onActivated: ControlCenterService.setShowLyrics(!ControlCenterService.showLyrics)
        }
    }

    Loader {
        active: MprisService.players.length > 1
        visible: active
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredHeight: active ? 26 : 0
        sourceComponent: ChameleonSelect {
            model: [qsTr("Automatic")].concat(MprisService.players.map(player => root.playerName(player)))
            currentIndex: MprisService.players.findIndex(player => player.dbusName === MprisService.selectedPlayer) + 1
            displayText: currentIndex > 0 ? currentText : qsTr("Auto · %1").arg(root.playerName(root.player))
            Accessible.name: qsTr("Playback source")
            onActivated: index => MprisService.select(index > 0 ? MprisService.players[index - 1] : null)
        }
    }

    Loader {
        active: root.playing && root.cardLive
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: active ? 22 : 0
        sourceComponent: SpectrumVis {
            implicitHeight: 22
            wanted: root.cardLive && root.enabled && root.panel.visible && root.playing
        }
    }

    // synced lyrics (LRCLIB) — here and in the player island's popup, which shows this card
    Loader {
        active: root.loaded && ControlCenterService.showLyrics && root.panel.visible && root.cardLive
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: active && item ? item.implicitHeight : 0
        sourceComponent: BentoLyrics {}
    }
}
