import QtQuick
import Quickshell
import qs.services

// NotesPen — where the pen of the bar is on a screen: ink runs into it and comes out of it. The module that opened the quick note
// comes first, then any on that screen; without one, the top of the screen above the notes.
QtObject {
    id: pen
    property var screen: null
    property var fixed: undefined                // test hook: a point
    function at(nearX) {
        if (pen.fixed !== undefined) return pen.fixed
        const here = m => !!m && m.effectiveVisible && !!m.bar && !!m.bar.screen && !!pen.screen && m.bar.screen.name === pen.screen.name
        const m = here(Ui.noteCaptureAnchor) ? Ui.noteCaptureAnchor : Ui.noteModules.find(here)
        const w = m ? m.QsWindow.window : null
        if (!w) return Qt.point(nearX, 12)
        const p = m.mapToItem(null, m.width / 2, m.height / 2)
        const a = w.anchors ?? {}
        return Qt.point(p.x + (a.right && !a.left ? pen.screen.width - w.width : 0), p.y + (a.bottom && !a.top ? pen.screen.height - w.height : 0))
    }
}
