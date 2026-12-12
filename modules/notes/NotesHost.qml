import QtQuick
import Quickshell
import qs.services

// NotesHost — the Inkform Notes windows, each loaded by URL so a broken one can't stop the shell (audit CL-1).
// The stage (NotesWindow), the Margin on the right edge (NotesMarginWindow) and the quick capture that drops from the bar.
Scope {
    LazyLoader { active: Ui.notesOpen; source: Qt.resolvedUrl("NotesWindow.qml") }
    LazyLoader { active: Ui.notesMarginOpen; source: Qt.resolvedUrl("NotesMarginWindow.qml") }
    LazyLoader { active: Ui.noteCaptureOpen; source: Qt.resolvedUrl("NotesCapture.qml") }
}
