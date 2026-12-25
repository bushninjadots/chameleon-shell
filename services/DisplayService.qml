pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "display/DisplayParse.js" as DP
import "state"

// DisplayService — Hyprland monitor manager with Super+P presets, resolution/Hz/scale tuning & 10s auto-revert.
Singleton {
    id: root

    property var monitors: []
    readonly property int count: monitors ? monitors.length : 0
    readonly property int activeCount: {
        let c = 0
        for (let i = 0; i < (monitors || []).length; i++) if (!monitors[i].disabled) c++
        return c
    }
    property bool busy: false
    property string errorMsg: ""
    property bool revertActive: false
    property int revertSeconds: 0
    property var _backupSpecs: []
    property var _nextSpecs: null

    function refresh() {
        if (!listProc.running) listProc.running = true
    }

    function clearError() { errorMsg = "" }

    function _applySpecs(specs, trackRevert) {
        if (!specs || !specs.length) return
        // an undo must never be lost: it waits for the change that is still being applied
        if (applyProc.running) { if (!trackRevert) _nextSpecs = specs; return }
        errorMsg = ""
        if (trackRevert) {
            if (!revertActive) _backupSpecs = DP.snapshotSpecs(monitors)
            revertSeconds = 10
            revertActive = _backupSpecs.length > 0
            if (revertActive) { revertTimer.restart(); trialUndo.hold({ session: session, specs: _backupSpecs }) }
        }
        busy = true
        applyProc.command = [Quickshell.shellDir + "/tools/display-ctl.sh", "apply"].concat(specs)
        applyProc.running = true
    }

    function applyPreset(preset) {
        const specs = DP.presetSpecs(monitors, preset)
        if (!specs.length) {
            errorMsg = qsTr("Preset %1 unavailable with current displays").arg(String(preset).toUpperCase())
            return
        }
        _applySpecs(specs, true)
    }

    function applyMonitor(monName, modeSpec, scale, enabled) {
        const mon = (monitors || []).find(m => m.name === monName)
        if (!mon) return
        if (enabled === false && activeCount <= 1 && !mon.disabled) {
            errorMsg = qsTr("Cannot disable the only active display")
            return
        }
        const spec = DP.modeSpec(mon, modeSpec, scale, enabled)
        if (spec) _applySpecs([spec], true)
    }

    function keepChanges() {
        revertTimer.stop()
        revertActive = false
        revertSeconds = 0
        _backupSpecs = []
        trialUndo.release()
    }

    function revertNow() {
        revertTimer.stop()
        const specs = _backupSpecs || []
        revertActive = false
        revertSeconds = 0
        _backupSpecs = []
        trialUndo.release()
        if (specs.length) _applySpecs(specs, false)
    }

    // A display change lives in the running Hyprland only, so a leftover undo counts for that same Hyprland and no other
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""
    TrialUndo {
        id: trialUndo
        path: ShellState.safeMode ? "" : ShellState.dir + "/pending-display.json"
        onRecovered: json => { const doc = JSON.parse(json); if (doc.session === root.session && Array.isArray(doc.specs)) root._applySpecs(doc.specs.map(String), false) }
    }

    Timer {
        id: revertTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.revertSeconds -= 1
            if (root.revertSeconds <= 0) root.revertNow()
        }
    }

    Timer { id: hotplugDebounce; interval: 450; onTriggered: root.refresh() }

    Component.onCompleted: refresh()

    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e && (e.name === "monitoradded" || e.name === "monitorremoved" || e.name === "configreloaded")) {
                hotplugDebounce.restart()
            }
        }
    }

    Process {
        id: listProc
        command: [Quickshell.shellDir + "/tools/display-ctl.sh", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.monitors = DP.parseMonitors(text)
        }
    }

    Process {
        id: applyProc
        property string errOut: ""
        stderr: StdioCollector { onStreamFinished: applyProc.errOut = text.trim() }
        onExited: code => {
            root.busy = false
            if (code !== 0) root.errorMsg = applyProc.errOut || qsTr("Display switch failed (%1)").arg(code)
            hotplugDebounce.restart()
            const next = root._nextSpecs
            root._nextSpecs = null
            if (next) Qt.callLater(() => root._applySpecs(next, false))
        }
    }
}
