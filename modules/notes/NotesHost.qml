import QtQuick
import Quickshell
import qs.services

// NotesHost — the Inkform Notes windows, each loaded by URL so a broken one can't stop the shell (audit CL-1).
// Quick capture now; the stage joins in Task 4.
Scope {
    LazyLoader { active: Ui.noteCaptureOpen; source: Qt.resolvedUrl("NotesCapture.qml") }
}
