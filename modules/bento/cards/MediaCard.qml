pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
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
        if (!loaded) return qsTr("MEDIA")
        const name = playerName(player)
        if (playing) return qsTr("PLAYING · %1").arg(name)
        if (player?.playbackState === MprisPlaybackState.Stopped) return qsTr("STOPPED · %1").arg(name)
        return qsTr("PAUSED · %1").arg(name)
    }

    RowLayout {
        id: mediaRow
        spacing: 9
        Layout.fillWidth: true

        Rectangle {
            radius: 5
            color: Theme.surface
            border.width: 1
            border.color: Theme.hairline
            clip: true
            Layout.preferredWidth: root.loaded ? 58 : 36
            Layout.preferredHeight: Layout.preferredWidth

            Image {
                id: cover
                anchors.fill: parent
                anchors.margins: 1
                source: root.loaded ? MprisService.artUrl : ""
                visible: status === Image.Ready
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(116, 116)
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
            spacing: 3
            Layout.fillWidth: true
            BentoLabel {
                text: root.playbackLabel()
                color: root.playing ? Theme.nominal : Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                Layout.fillWidth: true
            }
            BentoLabel {
                text: root.loaded ? MprisService.title : qsTr("Nothing playing")
                font.pixelSize: Theme.sizeLg
                maximumLineCount: 2
                wrapMode: Text.Wrap
                Layout.minimumWidth: 0
                Layout.fillWidth: true
            }
            BentoLabel {
                visible: root.loaded
                text: [MprisService.artist, MprisService.album].filter(Boolean).join(" · ") || root.playerName(root.player)
                font.pixelSize: Theme.sizeMd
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
        spacing: 5
        BentoMediaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            label: qsTr("‹ PREV")
            actionName: qsTr("Previous track")
            enabled: !!root.player?.canGoPrevious
            onActivated: MprisService.previous()
        }
        BentoMediaButton {
            Layout.fillWidth: true
            Layout.minimumWidth: 68
            primary: true
            label: root.playing ? qsTr("PAUSE") : qsTr("PLAY")
            enabled: !!root.player?.canTogglePlaying
            onActivated: MprisService.togglePlay()
        }
        BentoMediaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            label: qsTr("NEXT ›")
            actionName: qsTr("Next track")
            enabled: !!root.player?.canGoNext
            onActivated: MprisService.next()
        }
    }

    GridLayout {
        visible: root.loaded
        Layout.fillWidth: true
        columns: root.width >= 300 ? 5 : 4
        columnSpacing: 4
        rowSpacing: 4
        BentoMediaButton {
            visible: MprisService.canSeek
            Layout.fillWidth: true
            label: qsTr("−10s")
            actionName: qsTr("Back ten seconds")
            onActivated: MprisService.seek(-10)
        }
        BentoMediaButton {
            visible: root.shuffleSupported
            Layout.fillWidth: true
            label: qsTr("SHUFFLE")
            checkable: true
            selected: MprisService.shuffle
            onActivated: MprisService.toggleShuffle()
        }
        BentoMediaButton {
            visible: root.repeatSupported
            Layout.fillWidth: true
            label: MprisService.loopStatus === MprisLoopState.Track ? qsTr("REPEAT 1")
                : MprisService.loopStatus === MprisLoopState.Playlist ? qsTr("REPEAT ALL") : qsTr("REPEAT")
            actionName: qsTr("Change repeat mode. %1").arg(label)
            selected: MprisService.loopStatus !== MprisLoopState.None
            onActivated: MprisService.cycleLoop()
        }
        BentoMediaButton {
            visible: MprisService.canSeek
            Layout.fillWidth: true
            label: qsTr("+10s")
            actionName: qsTr("Forward ten seconds")
            onActivated: MprisService.seek(10)
        }
        BentoMediaButton {
            Layout.fillWidth: root.width >= 300
            Layout.columnSpan: root.width >= 300 ? 1 : 4
            Layout.alignment: root.width >= 300 ? Qt.AlignVCenter : Qt.AlignRight
            label: qsTr("LYRICS")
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
        sourceComponent: Controls.ComboBox {
            model: [qsTr("Automatic")].concat(MprisService.players.map(player => root.playerName(player)))
            currentIndex: MprisService.players.findIndex(player => player.dbusName === MprisService.selectedPlayer) + 1
            displayText: currentIndex > 0 ? currentText : qsTr("Auto · %1").arg(root.playerName(root.player))
            Accessible.name: qsTr("Playback source")
            font.family: Theme.font
            font.pixelSize: Theme.sizeMd
            palette.base: Theme.surface
            palette.button: Theme.surface
            palette.buttonText: Theme.text
            palette.text: Theme.text
            palette.highlight: Theme.elevated
            palette.highlightedText: Theme.text
            onActivated: index => MprisService.select(index > 0 ? MprisService.players[index - 1] : null)
        }
    }

    Loader {
        active: root.playing
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: active ? 22 : 0
        sourceComponent: SpectrumVis {
            implicitHeight: 22
            wanted: root.visible && root.enabled && root.panel.visible && root.playing
        }
    }

    // synced lyrics (LRCLIB) — here and in the player island's popup, which shows this card
    Loader {
        active: root.loaded && ControlCenterService.showLyrics && root.panel.visible
        visible: active
        Layout.fillWidth: true
        Layout.preferredHeight: active && item ? item.implicitHeight : 0
        sourceComponent: BentoLyrics {}
    }
}
