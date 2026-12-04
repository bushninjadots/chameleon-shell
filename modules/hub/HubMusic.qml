pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// HubMusic — music telemetry (sandbox .hub-music) on the real MPRIS player: track + artist in the display face,
// prev / play-pause / next, a 48-bar spectrum (AudioService's cava bins resampled; the hub holds spectrumUsers only
// while open, playing and motion is allowed), Low / Mid / High labels, a seek bar and a details row (album, player,
// spectrum source). The sandbox's "Enable synth audio" button drove its fake synth: here the header button cycles
// between MPRIS players when there is more than one.
HubSection {
    id: music
    required property var host

    faultline: music.host.faultline
    title: qsTr("Music telemetry")

    readonly property var player: MprisService.activePlayer
    readonly property var players: MprisService.players || []
    readonly property bool spectrumLive: music.host.motion && MprisService.playing && AudioService.spectrumActive
    readonly property var bars: {
        const src = AudioService.spectrum || [], n = src.length, out = []
        for (let i = 0; i < 48; i++) {
            if (!music.spectrumLive || n < 2) { out.push(0.045); continue }
            const f = i * (n - 1) / 47, a = Math.floor(f), b = Math.min(n - 1, a + 1), t = f - a
            out.push(Math.max(0.025, Math.min(1, (Number(src[a]) || 0) * (1 - t) + (Number(src[b]) || 0) * t)))
        }
        return out
    }
    function fmt(sec) {
        const s = Math.max(0, Math.floor(sec || 0))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }
    function cyclePlayer() {
        if (music.players.length < 2) return
        const i = music.players.indexOf(music.player)
        MprisService.select(music.players[(i + 1) % music.players.length])
    }

    headerRight: HubButton {
        visible: music.players.length > 1
        text: qsTr("Switch player")
        pixelSize: Theme.sizeMd
        onClicked: music.cyclePlayer()
    }

    Item {
        width: parent.width
        height: trackCol.implicitHeight + 20
        Column {
            id: trackCol
            y: 10
            width: parent.width - transport.width - 9
            HubText {
                width: parent.width
                text: MprisService.title
                font.family: Theme.fontDisplay
                font.pixelSize: Math.round(Theme.sizeXl * 1.7)
                font.weight: Font.Bold
                font.letterSpacing: -0.6
            }
            HubText {
                topPadding: 4
                width: parent.width
                text: MprisService.artist || (MprisService.hasPlayer ? qsTr("Unknown artist") : qsTr("No player running"))
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeLg
            }
        }
        Row {
            id: transport
            y: 10
            anchors.right: parent.right
            spacing: 7
            HubButton {
                icon: "prev"; iconSize: 18; label: qsTr("Previous track")
                enabled: !!music.player && music.player.canGoPrevious
                onClicked: MprisService.previous()
            }
            HubButton {
                icon: MprisService.playing ? "pause" : "play"; iconSize: 18
                label: MprisService.playing ? qsTr("Pause") : qsTr("Play")
                lit: MprisService.playing
                enabled: !!music.player && music.player.canTogglePlaying
                onClicked: MprisService.togglePlay()
            }
            HubButton {
                icon: "next"; iconSize: 18; label: qsTr("Next track")
                enabled: !!music.player && music.player.canGoNext
                onClicked: MprisService.next()
            }
        }
    }

    Row {
        id: spectrum
        width: parent.width
        height: 69
        spacing: Math.max(1, Math.min(4, Math.round(music.host.width * 0.0019)))
        Accessible.ignored: true
        Repeater {
            model: 48
            Rectangle {
                required property int index
                width: (spectrum.width - spectrum.spacing * 47) / 48
                height: spectrum.height
                color: index < 16 ? Theme.prismPrimary : Theme.text
                opacity: index < 16 ? 0.86 : index < 33 ? 0.65 : 0.43
                transform: Scale { origin.y: spectrum.height; yScale: music.bars[index] }
            }
        }
    }
    Rectangle { width: parent.width; height: 1; color: Theme.hairline }
    Item {
        width: parent.width
        height: 18
        Repeater {
            model: [qsTr("Low"), qsTr("Mid"), qsTr("High")]
            HubText {
                required property int index
                required property string modelData
                y: 5
                x: index === 0 ? 0 : index === 1 ? (parent.width - width) / 2 : parent.width - width
                text: modelData
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                Accessible.ignored: true
            }
        }
    }

    Item { width: 1; height: 12 }
    Item {
        width: parent.width
        height: 24
        HubText {
            id: posText
            anchors.verticalCenter: parent.verticalCenter
            text: music.fmt(MprisService.position)
            color: Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeSm
            font.features: { "tnum": 1 }
        }
        HubSlider {
            x: posText.width + 8
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - posText.width - lenText.width - 16
            label: qsTr("Playback position")
            enabled: MprisService.canSeek && MprisService.length > 0
            value: MprisService.progress
            valueText: posText.text
            stepSize: MprisService.length > 0 ? Math.min(1, 5 / MprisService.length) : 0.05
            onMoved: v => MprisService.seekTo(v * MprisService.length)
        }
        HubText {
            id: lenText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: music.fmt(MprisService.length)
            color: Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeSm
            font.features: { "tnum": 1 }
        }
    }

    Item { width: 1; height: 9 }
    Flow {
        width: parent.width
        spacing: 18
        Repeater {
            model: [
                { k: qsTr("Album"), v: MprisService.album || "—" },
                { k: qsTr("Player"), v: music.player ? (music.player.identity || music.player.dbusName) : "—" },
                { k: qsTr("Spectrum"), v: Theme.reducedMotion ? qsTr("Reduced motion") : music.spectrumLive ? qsTr("Live (cava)") : qsTr("Idle") }
            ]
            Column {
                required property var modelData
                spacing: 3
                HubText {
                    text: modelData.k.toUpperCase()
                    color: Theme.textSecondary
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeXs
                    font.letterSpacing: 0.4
                }
                HubText {
                    width: Math.min(implicitWidth, 220)
                    text: modelData.v
                    font.pixelSize: Theme.sizeLg
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
