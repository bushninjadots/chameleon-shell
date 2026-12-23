import QtQuick
import Quickshell
import qs.services

// NotesHost — the windows of the notes, each loaded by URL so a broken one can't stop the shell (audit CL-1): the page
// (NotesWindow: kept while its last ink settles after a close) and the quick note. The quick note's window is built once,
// idle, warmMs after the shell starts (Ui.noteCaptureWarm) and then kept, unmapped while closed, so its first open has no
// creation hitch.
Scope {
    id: host
    property int warmMs: 4000
    Timer { interval: host.warmMs; running: true; onTriggered: Ui.noteCaptureWarm = true }
    LazyLoader { active: Ui.notesOpen || Ui.notesSideOpen || Ui.notesAlive; source: Qt.resolvedUrl("NotesWindow.qml") }
    LazyLoader { active: Ui.noteCaptureOpen || Ui.noteCaptureAlive || Ui.noteCaptureWarm; source: Qt.resolvedUrl("NotesCaptureWindow.qml") }
}
