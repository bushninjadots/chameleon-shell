import QtQuick
import qs.services

// BarDotState — per-bar audio-reactive visualizer listening state, pointer hover sampler,
// and refcounted AudioService.spectrumUsers hold extracted from DynamicBar.
Item {
    id: root
    required property var bar
    // Restarting the timer toggles running. Keep the renderer mounted across those transitions.
    property bool dotPlaying: false
    readonly property var dotSettings: ShellState.geometry.dotVisualizer?.[bar.barId] || ({})
    readonly property bool watchPlayback: Boolean(bar.visible && bar.activeBar && !Ui.editMode
                                         && !AudioService.muted && dotSettings.dotEnabled !== false && !bar.ink?.sounds
                                         && (dotSettings.dotIntensity ?? 0.65) > 0)
    readonly property bool dotListening: watchPlayback && AudioService.playbackStreamRunning
    readonly property bool dotEnabled: dotListening && dotPlaying
    readonly property point dotPointer: dotHover.hovered ? dotHover.point.position : Qt.point(-1, -1)
    anchors.fill: parent

    HoverHandler {
        id: dotHover
        enabled: root.dotEnabled && root.dotSettings.dotPointer !== false
    }
    Timer {
        id: dotSilence
        interval: 450
        onTriggered: root.dotPlaying = false
    }

    function noteDotAudio() {
        if (!AudioService.spectrum.some(level => level > 0.02)) return
        dotPlaying = true
        dotSilence.restart()
    }

    Connections {
        target: AudioService
        enabled: root.dotListening
        function onSpectrumChanged() { root.noteDotAudio() }
    }

    onDotListeningChanged: {
        if (dotListening) noteDotAudio()
        else {
            dotSilence.stop()
            dotPlaying = false
        }
    }

    QtObject {
        id: dotSpectrum
        property bool holding: false
        property bool watching: false
        function syncHold() {
            if (holding === root.dotListening) return
            holding = root.dotListening
            AudioService.spectrumUsers += holding ? 1 : -1
        }
        function syncWatch() {
            if (watching === root.watchPlayback) return
            watching = root.watchPlayback
            AudioService.playbackStateUsers += watching ? 1 : -1
        }
        Component.onCompleted: { syncWatch(); syncHold() }
        property Connections listener: Connections {
            target: root
            function onDotListeningChanged() { dotSpectrum.syncHold() }
            function onWatchPlaybackChanged() { dotSpectrum.syncWatch() }
        }
        Component.onDestruction: {
            if (holding) AudioService.spectrumUsers--
            if (watching) AudioService.playbackStateUsers--
        }
    }
}
