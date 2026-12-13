import QtQuick
import Quickshell
import Quickshell.Io
import "NotesLogic.js" as N

// ReminderToast — one reminder's notification, asked for through notify-send with Done / Snooze actions (argument array,
// no shell). notify-send -A waits until the toast is answered or closed and prints the chosen action's name; this object
// lives for that wait, so the shell never blocks on it, and then removes itself. answered(itemId, "done" | "snooze")
// when a button was pressed; dismissed (no output, exit 0) says nothing. A notify-send that cannot do -A exits non-zero
// without an answer: the plain toast (`fallback`) goes out instead, so a reminder is never lost.
Process {
    id: root
    required property string itemId
    property var fallback: []                   // the plain notify-send argument array
    property bool _exited: false
    property int _code: 0
    property bool _read: false
    property string _out: ""
    signal answered(string itemId, string action)

    running: true
    stdout: StdioCollector {
        onStreamFinished: { root._out = text; root._read = true; root._settle() }
    }
    onExited: code => { root._code = code; root._exited = true; root._settle() }

    function _settle() {
        if (!_exited || !_read) return
        const a = N.reminderAnswer(_out)
        if (a !== "") answered(itemId, a)
        else if (_code !== 0 && fallback.length) Quickshell.execDetached(fallback)
        Qt.callLater(root.destroy)
    }
}
