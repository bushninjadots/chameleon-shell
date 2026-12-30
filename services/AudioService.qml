pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// AudioService — PipeWire default sink, output device switching, per-app playback streams,
// and on-demand 16-bin cava audio spectrum.
Singleton {
    id: root

    // ── Core public API (preserved from CHAM-3) ─────────────────────────────────────────────────────
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool micMuted: !!source?.audio?.muted
    readonly property real volume: sink && sink.audio && !isNaN(sink.audio.volume)
                                 ? Math.max(0, Math.min(1, sink.audio.volume))
                                 : 0
    readonly property bool muted: sink && sink.audio ? Boolean(sink.audio.muted) : false

    property int spectrumUsers: 0
    property int playbackStateUsers: 0
    readonly property bool spectrumActive: spectrumUsers > 0
    property int cavaRetries: 0
    readonly property int spectrumBins: 32
    property var spectrum: new Array(32).fill(0)

    function setVolume(v) {
        if (!sink || !sink.audio) return
        const clamped = Math.max(0, Math.min(1, Number(v) || 0))
        sink.audio.volume = clamped
    }

    // asks for sound, however often it is called: a drag must not flip it back before the new state has come in
    function unmute() { if (muted) sink.audio.muted = false }

    function toggleMute() {
        if (!sink || !sink.audio) return
        sink.audio.muted = !sink.audio.muted
    }

    // ── Extended API for MixerDrawer (CHAM-10) ──────────────────────────────────────────────────────
    readonly property var _allNodes: Pipewire.nodes ? Pipewire.nodes.values : []

    // Output hardware/virtual sinks (Audio/Sink)
    readonly property var sinks: {
        const out = []
        const list = root._allNodes || []
        for (let i = 0; i < list.length; i++) {
            const n = list[i]
            if (n && n.audio && n.isSink && !n.isStream && n.name !== "chameleon_eq") out.push(n)      // not the equaliser's own (tools/equaliser.py)
        }
        return out
    }

    readonly property var sources: root._allNodes.filter(node =>
        node && node.audio && !node.isStream && (node.properties || {})["media.class"] === "Audio/Source")

    // Per-app playback streams (Stream/Output/Audio, excluding cava capture)
    readonly property var streams: {
        const out = []
        const list = root._allNodes || []
        for (let i = 0; i < list.length; i++) {
            const n = list[i]
            if (!n || !n.audio || !n.isStream) continue
            const p = n.properties || {}
            const mclass = p["media.class"] || ""
            if (mclass && mclass !== "Stream/Output/Audio") continue
            const app = (p["application.name"] || "").toLowerCase()
            if (app === "cava" || n.name === "chameleon_eq_out") continue
            out.push(n)
        }
        return out
    }

    readonly property var playbackLinks: playbackStateUsers > 0 ? (Pipewire.links?.values || []) : []
    readonly property bool playbackStreamRunning: playbackLinks.some(link =>
        link?.state === PwLinkState.Active && streams.some(stream => stream.id === link.source?.id))
    PwObjectTracker { objects: root.playbackLinks }

    function sinkLabel(node) {
        if (!node) return "No sound output"
        return node.description || node.nickname || node.name || "Output Device"
    }

    function streamLabel(node) {
        if (!node) return "Audio Stream"
        const p = node.properties || {}
        return p["application.name"] || p["node.description"] || node.description || node.nickname || node.name || "Audio Stream"
    }

    function streamMedia(node) {
        if (!node || !node.properties) return ""
        const m = node.properties["media.name"] || ""
        return m === streamLabel(node) ? "" : m
    }

    function streamIcon(node) {
        if (!node || !node.properties) return ""
        return node.properties["application.icon-name"] || node.properties["node.icon-name"] || ""
    }

    function setDefaultSink(node) {
        if (!node) return
        Pipewire.preferredDefaultAudioSink = node
    }

    function setDefaultSource(node) {
        if (node && sources.includes(node)) Pipewire.preferredDefaultAudioSource = node
    }

    function toggleMicMute() {
        if (source?.audio) source.audio.muted = !source.audio.muted
    }

    function setNodeVolume(node, v) {
        if (!node || !node.audio) return
        const clamped = Math.max(0, Math.min(1, Number(v) || 0))
        node.audio.volume = clamped
    }

    function toggleNodeMute(node) {
        if (!node || !node.audio) return
        node.audio.muted = !node.audio.muted
    }

    property string _lastRaw: ""   // last cava line parsed (onRead skips repeats)
    function _clearSpectrum() {
        if (root.spectrum && root.spectrum.length === root.spectrumBins
                && !root.spectrum.some(v => v !== 0)) return
        root.spectrum = new Array(root.spectrumBins).fill(0)
    }

    // Copy only live nodes. A single undefined entry invalidates the entire tracker list.
    function trackedNodes() {
        const nodes = root._allNodes || []
        const tracked = []
        for (let i = 0; i < nodes.length; ++i) {
            const node = nodes[i]
            if (node instanceof PwNode) tracked.push(node)
        }
        for (const node of [root.sink, root.source]) {
            if (node instanceof PwNode && !tracked.includes(node)) tracked.push(node)
        }
        return tracked
    }

    PwObjectTracker {
        id: nodeTracker
        // Keep the QObject list independent of binding teardown on reload.
        // Only assign complete snapshots, including the initial node list.
        readonly property var nodes: root.trackedNodes()
        onNodesChanged: nodeTracker.objects = nodeTracker.nodes || []
        Component.onCompleted: nodeTracker.objects = nodeTracker.nodes || []
    }

    onSpectrumActiveChanged: {
        cavaRetries = 0; cavaRetry.stop()
        cavaProc.running = spectrumActive
        if (!spectrumActive) root._clearSpectrum()
    }

    // raw ASCII cava stream (spectrumBins bars); runs while spectrumUsers > 0
    // 32 bins (2026-11-27, was 16): enough for the visualiser styles (components/SpectrumVis) to read smoothly
    Process {
        id: cavaProc
        running: false                       // driven by onSpectrumActiveChanged + cavaRetry (no binding to break)
        command: [Quickshell.shellDir + "/tools/pdeath-exec.sh", "cava", "-p", Quickshell.shellDir + "/tools/cava-raw.conf"]   // keep bars = spectrumBins
        stdout: SplitParser {
            onRead: (line) => {
                if (!root.spectrumActive || !cavaProc.running) return
                const raw = line.trim()
                if (!raw) return
                root.cavaRetries = 0
                // the same frame again (silence sends "0;0;…" 30 times a second): nothing to parse, nothing to allocate.
                // Parsing it anyway made ~40 KB/s of garbage while idle, and the GC pauses that came with it.
                if (raw === root._lastRaw) return
                root._lastRaw = raw
                const parts = raw.split(";")
                const count = root.spectrumBins, bins = new Array(count)
                let any = false
                for (let i = 0; i < count; i++) {
                    const n = i < parts.length ? Number(parts[i]) : 0
                    bins[i] = isNaN(n) ? 0 : Math.max(0, Math.min(1, n / 100.0))
                    if (bins[i] > 0) any = true
                }
                // silence: cava keeps sending zero frames at 30 fps; one is enough (each new array repaints every
                // visualiser on screen, so a paused player cost 30 full repaints a second)
                if (!any) { root._clearSpectrum(); return }
                root.spectrum = bins
            }
        }
        // crash or missing binary while wanted → clear stale frames + backoff retry (3s, 6s, 12s…, cap 5); intentional stops clear spectrumActive first
        onRunningChanged: {
            root._lastRaw = ""   // a new cava run parses its first frame whatever it is
            if (running) return
            root._clearSpectrum()
            if (root.spectrumActive && root.cavaRetries < 5) cavaRetry.start()
        }
    }

    Timer {
        id: cavaRetry
        interval: 3000 * Math.pow(2, root.cavaRetries)
        onTriggered: { root.cavaRetries++; if (root.spectrumActive && !cavaProc.running) cavaProc.running = true }
    }
    Component.onCompleted: cavaProc.running = spectrumActive
}
