pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// WallProbes — WallpaperService's background probes, one run at a time each: the Matugen palette
// (tools/matugen-refresh.sh, serialized with the apply worker), the five-colour swatch and the luminance.
// wall-probe.sh swatch/luma read the cached thumbnail (25-35 ms) instead of decoding the 4-8K original (1-2 s).
QtObject {
    id: root
    required property string toolDir
    required property string current
    required property string activeScheme
    required property string activeMode     // light | dark (Theme.deskLight)
    property string lastScheme: ""
    property string lastMode: ""
    property string paletteError: ""
    property var swatch: []
    property string swatchFor: ""
    property real bgLuminance: 0.15

    property var _palettePending: null
    function runMatugen(path, scheme, mode) {
        const m = mode === "light" ? "light" : "dark"
        if (matugenProc.running && matugenProc.job?.path === path && matugenProc.job?.scheme === scheme && matugenProc.job?.mode === m) return
        _palettePending = { path: path, scheme: scheme, mode: m }
        _pumpPalette()
    }
    function _pumpPalette() {
        if (matugenProc.running || matugenProc.job || !_palettePending) return
        const job = _palettePending
        _palettePending = null
        if (job.path !== current || ShellState.theme.source !== "matugen") return
        matugenProc.job = job
        matugenProc.command = ["bash", root.toolDir + "/matugen-refresh.sh", job.path, job.scheme, job.mode]
        matugenProc.running = true
    }
    property Process _matugenProcess: Process {
        id: matugenProc
        property var job: null
        onExited: code => {
            const finished = job
            job = null
            if (finished && finished.path === root.current && finished.scheme === root.activeScheme && finished.mode === root.activeMode) {
                if (code === 0) { root.lastScheme = finished.scheme; root.lastMode = finished.mode; root.paletteError = "" }
                else root.paletteError = qsTr("Palette generation failed or was superseded (%1)").arg(code)
            }
            Qt.callLater(root._pumpPalette)
        }
    }

    property string _want: ""
    function requestSwatch(path) { if (_want === path && (swatchProc.running || swatchFor === path)) return; _want = path; swatchTimer.restart() }
    property Timer _swatchTimer: Timer { id: swatchTimer; interval: 80; onTriggered: if (!swatchProc.running && root._want && root._want !== root.swatchFor) { swatchProc.target = root._want; swatchProc.running = true } }
    property Process _swatchProcess: Process {
        id: swatchProc
        onExited: if (root._want && root._want !== target) swatchTimer.restart()
        property string target: ""
        command: [root.toolDir + "/wall-probe.sh", "swatch", target]
        stdout: StdioCollector {
            onStreamFinished: {
                const cols = (text.match(/#[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?\b/g) || []).slice(0, 5).map(s => "#" + s.slice(1, 7))
                if (root._want === swatchProc.target) { root.swatch = cols; root.swatchFor = swatchProc.target }
            }
        }
    }

    property string _lumaPending: ""
    function measureLuminance(path) {
        if (!path) return
        _lumaPending = path
        _pumpLuma()
    }
    function _pumpLuma() {
        if (lumaProc.running || !_lumaPending) return
        lumaProc.target = _lumaPending; _lumaPending = ""
        lumaProc.command = [root.toolDir + "/wall-probe.sh", "luma", lumaProc.target]
        lumaProc.running = true
    }
    property Process _lumaProcess: Process {
        id: lumaProc
        property string target: ""
        onExited: Qt.callLater(root._pumpLuma)
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseFloat(text.trim())
                if (lumaProc.target === root.current && !isNaN(v)) root.bgLuminance = Math.max(0, Math.min(1, v))
            }
        }
    }
}
