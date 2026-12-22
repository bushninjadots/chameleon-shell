import QtQuick
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N
import "../../services/notes/NotesRepeat.js" as R

// AdvanceUndo — the one-line undo offer of a repeating to-do's advance, shared by the side panel (SideTodoList) and the
// full view (NotesList): offer(item) shows "NEXT · SAT 12 DEC 09:00 · CTRL+Z UNDO" (the item after the advance) for
// R.ADVANCE_MS (the store's double-tick guard window, not motion: reduced motion keeps it); undo() — the host's Ctrl+Z,
// or a click here — asks NotesService.undoAdvance and drops the offer. The host sets the font size and the placement.
LauncherLabel {
    id: root
    property var advanced: null               // { id, text }: the to-do just moved on | null
    signal undone()                           // the store took the advance back

    function lineFor(m) { return qsTr("NEXT · %1 · CTRL+Z UNDO").arg(N.dayLabel(m.day) + (m.remindAt > 0 ? " " + Qt.formatTime(new Date(m.remindAt), "HH:mm") : "")) }
    function offer(m) { advanced = { id: m.id, text: lineFor(m) }; timer.restart() }
    function clear() { advanced = null; timer.stop() }
    function undo() {   // -> true when the store took it back
        if (!advanced) return false
        const ok = NotesService.undoAdvance(advanced.id)
        clear()
        if (ok) undone()
        return ok
    }

    visible: advanced !== null
    text: advanced ? advanced.text : ""
    color: Theme.textSecondary
    elide: Text.ElideRight
    leftPadding: 8; rightPadding: 8; topPadding: 3; bottomPadding: 3
    Rectangle {
        z: -1; anchors.fill: parent; radius: Theme.corner(5)
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
        border.width: 1; border.color: Theme.hairline
    }
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: root.undo()
    Timer { id: timer; interval: R.ADVANCE_MS; onTriggered: root.advanced = null }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.undo() }
}
