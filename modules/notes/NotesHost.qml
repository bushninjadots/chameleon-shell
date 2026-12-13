import QtQuick
import Quickshell
import qs.services

// NotesHost — the Inkform Notes windows, each loaded by URL so a broken one can't stop the shell (audit CL-1).
// The stage (NotesWindow), the side panel beside the focused window (NotesSideWindow: kept while it withdraws after a
// close) and the quick capture beside the focused window (kept while it folds back into its line).
Scope {
    LazyLoader { active: Ui.notesOpen; source: Qt.resolvedUrl("NotesWindow.qml") }
    LazyLoader { active: Ui.notesSideOpen || Ui.notesSideAlive; source: Qt.resolvedUrl("NotesSideWindow.qml") }
    LazyLoader { active: Ui.noteCaptureOpen || Ui.noteCaptureAlive; source: Qt.resolvedUrl("NotesCaptureWindow.qml") }
}
