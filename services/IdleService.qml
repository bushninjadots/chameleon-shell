pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// IdleService — the idle times (dim, lock, screen off, suspend) hypridle runs, read from ~/.config/hypr/settings.json and
// changed through tools/idle-settings.sh, which also says who runs them (`state`: running, backend, own, missing, …) and
// starts hypridle on a computer that has no idle setup of its own. Missing keys read as the script's defaults; suspend: never.
Singleton {
    id: root
    property int dim: 270
    property int lock: 300
    property int screenOff: 600
    property int suspend: 0
    property bool suspendOnAc: false
    property bool lockSound: true          // sounds.lock in the same file, kept by tools/privacy.py
    property string error: ""
    readonly property bool busy: writer.running || root._queue.length > 0
    property var _queue: []
    property string state: ""              // the word idle-settings.sh status prints; "" = not asked yet
    readonly property bool theirs: state === "own" || state === "own-stopped"      // the user's own setup: ours changes nothing
    readonly property bool works: state === "running" || state === "backend" || state === "own"
    function check() { if (!asker.running) asker.running = true }
    function start() { starter.running = true }

    function _read(t) {
        let all = {}
        try { all = JSON.parse(t || "{}") || {} } catch (e) { return }
        const idle = all.idle || {}
        root.lockSound = (all.sounds || {}).lock !== false
        const n = (v, d) => (v === undefined || v === null || !isFinite(Number(v))) ? d : Math.max(0, Math.round(Number(v)))
        root.dim = n(idle.dim, 270); root.lock = n(idle.lock, 300); root.screenOff = n(idle.screen_off, 600)
        root.suspend = n(idle.suspend, 0); root.suspendOnAc = idle.suspend_on_ac === true
    }
    function setLockSound(on) { root.lockSound = on; Quickshell.execDetached(["python3", Quickshell.shellDir + "/tools/privacy.py", "pref", "lock_sound", String(on)]) }
    // key: dim | lock | screen_off | suspend (seconds, 0 = never) or suspend_on_ac (bool); shown at once, saved in order
    function set(key, value) {
        if (key === "dim") root.dim = value
        else if (key === "lock") root.lock = value
        else if (key === "screen_off") root.screenOff = value
        else if (key === "suspend") root.suspend = value
        else if (key === "suspend_on_ac") root.suspendOnAc = value
        else return
        root._queue = root._queue.filter(q => q[0] !== key).concat([[key, String(value)]])
        root._next()
    }
    function _next() {
        if (writer.running || root._queue.length === 0) return
        const q = root._queue[0]
        root._queue = root._queue.slice(1)
        root.error = ""
        writer.command = [Quickshell.shellDir + "/tools/idle-settings.sh", "set", q[0], q[1]]
        writer.running = true
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/hypr/settings.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root._read(text())
    }
    Process {
        id: writer
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code !== 0) root.error = err.text.trim() || qsTr("[!] Could not save the idle settings (exit %1)").arg(code)
            if (root._queue.length > 0) root._next()
            else { file.reload(); root.check() }
        }
    }
    Process {
        id: starter
        command: [Quickshell.shellDir + "/tools/idle-settings.sh", "start"]
        onExited: root.check()
    }
    Process {
        id: asker
        command: [Quickshell.shellDir + "/tools/idle-settings.sh", "status"]
        stdout: StdioCollector { onStreamFinished: root.state = text.trim() }
    }
}
