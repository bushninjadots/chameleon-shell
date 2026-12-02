pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CaffeineService — keep the session awake (no dim / lock / suspend from hypridle). The Wayland idle inhibitor
// itself lives on a 1 px layer window in shell.qml, created only while this is on. Kept for the session.
Singleton {
    id: root
    property bool enabled: false
    property bool _restored: false
    function setEnabled(on) {
        root.enabled = Boolean(on)
        if (root._restored) saved.setText(root.enabled ? "on" : "off")
    }
    FileView {
        id: saved
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/chameleon-caffeine"
        preload: true
        printErrors: false
        onLoaded: { root.enabled = text().trim() === "on"; root._restored = true }
        onLoadFailed: root._restored = true
    }
}
