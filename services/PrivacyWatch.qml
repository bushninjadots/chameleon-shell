pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// PrivacyWatch — who is using the mic, camera or screen right now. privacy-watch.service
// (~/.config/hypr/scripts/privacy-watch.py) rewrites $XDG_RUNTIME_DIR/hypr-privacy.json atomically on every change
// ({mic: [apps], cam: [apps], screen: [apps], since, share_mode}); this watches that file (inotify, no timer).
// No service or no file: available false and every list empty. The privacy bar module, the prism pin
// (modules/bar/PrismFlash.qml) and Bento's PRIVACY tile read it; PrivacyPanel holds the controls.
Singleton {
    id: root

    property bool available: false
    property var mic: []
    property var cam: []
    property var screen: []
    readonly property bool active: root.mic.length > 0 || root.cam.length > 0 || root.screen.length > 0
    // short tags for what is in use, in a fixed order: ["MIC", "CAM", "SCR"]
    readonly property var tags: (root.mic.length ? ["MIC"] : []).concat(root.cam.length ? ["CAM"] : [], root.screen.length ? ["SCR"] : [])
    // "Microphone: Firefox. Screen: OBS" for screen readers and tooltips
    readonly property string summary: [[qsTr("Microphone"), root.mic], [qsTr("Camera"), root.cam], [qsTr("Screen"), root.screen]]
        .filter(p => p[1].length > 0).map(p => p[0] + ": " + p[1].join(", ")).join(". ")

    function _names(list) {
        return (Array.isArray(list) ? list : []).map(x => typeof x === "string" ? x : String((x && (x.app || x.name)) || "?"))
    }
    function _clear() { root.available = false; root.mic = []; root.cam = []; root.screen = [] }

    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/hypr-privacy.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let j = null
            try { j = JSON.parse(text()) } catch (e) { root._clear(); return }
            if (!j || typeof j !== "object") { root._clear(); return }
            root.mic = root._names(j.mic)
            root.cam = root._names(j.cam)
            root.screen = root._names(j.screen)
            root.available = true
        }
        onLoadFailed: root._clear()
    }
}
