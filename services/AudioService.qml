pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// AudioService — PipeWire default sink volume/mute + on-demand 16-bin cava audio spectrum.
Singleton {
    id: root

    // Public API (matches AGENTS.md work split)
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property real volume: sink && sink.audio && !isNaN(sink.audio.volume)
                                 ? Math.max(0, Math.min(1, sink.audio.volume))
                                 : 0
    readonly property bool muted: sink && sink.audio ? Boolean(sink.audio.muted) : false

    property bool spectrumWanted: false
    property var spectrum: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    function setVolume(v) {
        if (!sink || !sink.audio) return
        const clamped = Math.max(0, Math.min(1, Number(v) || 0))
        sink.audio.volume = clamped
    }

    function toggleMute() {
        if (!sink || !sink.audio) return
        sink.audio.muted = !sink.audio.muted
    }

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    onSpectrumWantedChanged: {
        if (!spectrumWanted) {
            root.spectrum = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        }
    }

    // 16-bar raw ASCII cava stream; only runs while spectrumWanted is true
    Process {
        id: cavaProc
        running: root.spectrumWanted
        command: [
            "bash", "-c",
            "exec cava -p <(printf '[general]\\nbars = 16\\nframerate = 30\\nautosens = 1\\n[output]\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\nbar_delimiter = 59\\n')"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                const raw = line.trim()
                if (!raw) return
                const parts = raw.split(";")
                const bins = new Array(16)
                for (let i = 0; i < 16; i++) {
                    const n = i < parts.length ? Number(parts[i]) : 0
                    bins[i] = isNaN(n) ? 0 : Math.max(0, Math.min(1, n / 100.0))
                }
                root.spectrum = bins
            }
        }
    }
}
