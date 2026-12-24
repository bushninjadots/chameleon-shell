import QtQuick
import Quickshell.Io

// TrialUndo — keeps the way back from a 10 s trial change on disk, so a restart or a crash inside the countdown still ends
// in the old settings. hold(doc) when a trial starts or grows, release() when it is kept or undone. If the last run ended
// with a trial open, recovered(json) fires once at startup, as soon as `ready`; the file is emptied first, so a bad undo
// can never repeat on every start.
QtObject {
    id: trial
    required property string path      // "" = off (safe mode)
    property bool ready: true
    signal recovered(string json)      // text, not an object: a var signal turns its lists into something Array.isArray refuses

    property bool _held: false
    property bool _settled: false      // the leftover was dealt with, or a new trial made it moot
    property string _left: ""

    function hold(doc) {
        if (!path) return
        _settled = true; _left = ""; _held = true
        file.setText(JSON.stringify(doc) + "\n")
    }
    function release() {
        if (!_held) return
        _held = false
        file.setText("{}\n")
    }
    function _offer() {
        if (_settled || !ready || !_left) return
        const json = _left
        _settled = true; _left = ""
        file.setText("{}\n")
        recovered(json)
    }
    onReadyChanged: _offer()

    property FileView file: FileView {
        path: trial.path
        atomicWrites: true; printErrors: false
        onLoaded: {
            if (trial._settled || trial._left) return
            let doc = null
            try { doc = JSON.parse(text()) } catch (e) { return }
            if (!doc || typeof doc !== "object" || !Object.keys(doc).length) return
            trial._left = JSON.stringify(doc)
            trial._offer()
        }
    }
}
