pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."

// ContextOverrides — applies transient Hyprland blur/shadow suspension during gaming/battery contexts
// without touching ShellState.hypr or persisting to disk.
Scope {
    id: root
    property bool suspendFx: false
    property bool _applied: false

    function sync() {
        if (!Hypr._backendReady) return
        if (suspendFx && !_applied) {
            _applied = true
            Hypr.setOptions({ "decoration:blur:enabled": false, "decoration:shadow:enabled": false })
        } else if (!suspendFx && _applied) {
            _applied = false
            const dec = (ShellState.hypr && ShellState.hypr.decoration) || {}
            Hypr.setOptions({
                "decoration:blur:enabled": dec.blur_enabled !== false,
                "decoration:shadow:enabled": dec.shadow_enabled !== false
            })
        }
    }

    onSuspendFxChanged: if (suspendFx || _applied) sync()
    Connections {
        target: (root.suspendFx || root._applied) ? Hypr : null
        function on_BackendReadyChanged() { root.sync() }
    }
    Component.onDestruction: if (_applied) {
        _applied = false
        const dec = (ShellState.hypr && ShellState.hypr.decoration) || {}
        Hypr.setOptions({
            "decoration:blur:enabled": dec.blur_enabled !== false,
            "decoration:shadow:enabled": dec.shadow_enabled !== false
        })
    }
}
