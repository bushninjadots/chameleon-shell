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
    readonly property bool dotListening: Boolean(bar.visible && bar.activeBar && !Ui.editMode
                                         && !AudioService.muted && dotSettings.dotEnabled !== false
                                         && (dotSettings.dotIntensity ?? 0.65) > 0
                                         && AudioService.streams.length > 0)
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
        function syncHold() {
            if (holding === root.dotListening) return
            holding = root.dotListening
            AudioService.spectrumUsers += holding ? 1 : -1
        }
        Component.onCompleted: syncHold()
        property Connections listener: Connections {
            target: root
            function onDotListeningChanged() { dotSpectrum.syncHold() }
        }
        Component.onDestruction: if (holding) AudioService.spectrumUsers--
    }
}
