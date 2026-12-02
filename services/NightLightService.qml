pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// NightLightService — warm screen via hyprsunset (tools/night-light.sh). On/off and the warmth are kept for the
// session in $XDG_RUNTIME_DIR, so a shell restart restores them but a new login starts neutral.
Singleton {
    id: root
    property bool enabled: false
    property int temperature: 4500           // kelvin, 2500..6000
    property string error: ""
    property bool _restored: false

    function setEnabled(on) { root.enabled = Boolean(on); _apply(); _save() }
    function setTemperature(k) {
        root.temperature = Math.max(2500, Math.min(6000, Math.round(Number(k) / 100) * 100 || 4500))
        if (root.enabled) _apply()
        _save()
    }
    function _apply() {
        if (proc.running) { proc.again = true; return }
        proc.command = [Quickshell.shellDir + "/tools/night-light.sh"].concat(root.enabled ? ["on", String(root.temperature)] : ["off"])
        proc.running = true
    }
    function _save() { if (root._restored) saved.setText(JSON.stringify({ enabled: root.enabled, temperature: root.temperature })) }

    Process {
        id: proc
        property bool again: false
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim() }
        onExited: code => {
            if (code === 0) root.error = ""
            else if (code === 3 && root.enabled) root.enabled = false
            if (again) { again = false; root._apply() }
        }
    }
    FileView {
        id: saved
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/chameleon-nightlight.json"
        preload: true
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.temperature = Math.max(2500, Math.min(6000, Number(j.temperature) || 4500))
                root.enabled = j.enabled === true
                if (root.enabled) root._apply()
            } catch (e) {}
            root._restored = true
        }
        onLoadFailed: root._restored = true
    }
}
