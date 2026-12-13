import QtQuick
import Quickshell
import Quickshell.Io
import "NotesLogic.js" as N

// ReminderToast — one reminder's notification, asked for through notify-send with Done / Snooze actions (argument array,
// no shell). notify-send -A waits until the toast is answered or closed and prints the chosen action's name; this object
// lives for that wait, so the shell never blocks on it, and then removes itself. answered(itemId, "done" | "snooze")
// when a button was pressed; dismissed (no output, exit 0) says nothing. A notify-send that cannot do -A exits non-zero
// without an answer: the plain toast goes out instead, so a reminder is never lost. The wait is cut after 24 h (the
// watchdog: no process outlives a day, and an ignored toast is not answered late), and a teardown or the watchdog never
// sends the plain toast (a reload must not duplicate it).
Process {
    id: root
    required property string itemId
    property string itemText: ""
    property string title: ""                   // the summary (N.reminderTitle)
    property string doneLabel: "Done"
    property string snoozeLabel: "Snooze 10 min"
    property int watchdogMs: 86400000
    readonly property var _head: ["notify-send", "-u", "critical", "-a", "Chameleon"]
    readonly property var _tail: ["--", title, itemText]
    property bool _exited: false
    property int _code: 0
    property bool _read: false
    property bool _quiet: false                 // killed on purpose (watchdog, teardown): no fallback
    property string _out: ""
    signal answered(string itemId, string action)

    command: _head.concat(["-A", "done=" + doneLabel, "-A", "snooze=" + snoozeLabel], _tail)
    running: true
    stdout: StdioCollector {
        onStreamFinished: { root._out = text; root._read = true; root._settle() }
    }
    onExited: code => { root._code = code; root._exited = true; root._settle() }
    property QtObject _dog: Timer { interval: root.watchdogMs; running: root.running; onTriggered: { root._quiet = true; root.running = false } }
    Component.onDestruction: _quiet = true

    // a short plain toast, e.g. "[!] NOT SAVED" when a button's change was refused
    function say(text) { Quickshell.execDetached(_head.concat(["--", title, text])) }

    function _settle() {
        if (!_exited || !(_read || _quiet)) return
        const a = _quiet ? "" : N.reminderAnswer(_out)
        if (a !== "") answered(itemId, a)
        else if (_code !== 0 && !_quiet) Quickshell.execDetached(_head.concat(_tail))
        Qt.callLater(root.destroy)
    }
}
