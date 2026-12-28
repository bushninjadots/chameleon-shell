import QtQuick
import Quickshell
import Quickshell.Io
import "NotifKeep.js" as Keep

// NotifStore — keeps the notification history over a restart: $XDG_STATE_HOME/chameleon/notifications.json, for you alone to
// read (made with mode 0600; a write keeps the mode). It is read at once, before anything counts the notifications, and
// written as soon as one comes, then at most twice a second (systemd stops the shell without a goodbye). Turned off (SYSTEM › LOCK & PRIVACY), what was kept is erased.
Item {
    id: store
    property bool on: true
    property var list: []
    property bool ready: false              // the file is there and may be written
    property string written: ""
    readonly property string path: (Quickshell.env("CHAMELEON_STATE_DIR") || (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/chameleon") + "/notifications.json"

    function load() {
        const raw = file.text()
        if (!file.loaded) return []         // no file yet, or one that can't be read: onLoadFailed
        const old = Keep.unpack(raw)
        if (old === null && raw.trim() !== "") console.warn("chameleon: notifications.json is not a history, starting a new one")
        written = raw
        ready = true
        return old || []
    }
    function save() {
        if (!ready) return
        const text = Keep.pack(on ? list : [])
        if (text === written) return
        written = text
        file.setText(text)
    }
    function flush() { file.blockWrites = true; save(); ready = false }     // quit or reload: what closes after this is not taken away

    function changed() { if (wait.running) wait.again = true; else { save(); wait.start() } }
    onListChanged: if (ready) Qt.callLater(changed)
    onOnChanged: if (ready) save()
    onReadyChanged: if (ready) Qt.callLater(changed)
    Timer { id: wait; property bool again: false; interval: 500; onTriggered: if (again) { again = false; store.changed() } }

    FileView {
        id: file
        path: store.path
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoadFailed: e => {
            if (e === FileViewError.FileNotFound) make.running = true
            else console.warn("chameleon: notifications.json can't be read:", FileViewError.toString(e))
        }
        onSaveFailed: e => { store.written = ""; console.warn("chameleon: notifications.json was not saved:", FileViewError.toString(e)) }
    }
    Process {
        id: make
        command: ["install", "-D", "-m", "600", "/dev/null", store.path]
        onExited: code => { if (code === 0) store.ready = true; else console.warn("chameleon: notifications.json can't be made") }
    }
}
