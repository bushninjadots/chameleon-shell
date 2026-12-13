import QtQuick
import Quickshell
import qs.services

// NotesHost — the Inkform Notes windows, each loaded by URL so a broken one can't stop the shell (audit CL-1).
// The stage (NotesWindow), the side panel beside the focused window (NotesSideWindow: kept while it withdraws after a
// close) and the quick capture beside the focused window. The capture window is built once, idle, warmMs after the shell
// starts (Ui.noteCaptureWarm) and then kept, unmapped while closed, so its first open has no creation hitch.
Scope {
    id: host
    property int warmMs: 4000
    Timer { interval: host.warmMs; running: true; onTriggered: Ui.noteCaptureWarm = true }
    LazyLoader { active: Ui.notesOpen; source: Qt.resolvedUrl("NotesWindow.qml") }
    LazyLoader { active: Ui.notesSideOpen || Ui.notesSideAlive; source: Qt.resolvedUrl("NotesSideWindow.qml") }
    LazyLoader { active: Ui.noteCaptureOpen || Ui.noteCaptureAlive || Ui.noteCaptureWarm; source: Qt.resolvedUrl("NotesCaptureWindow.qml") }
}
