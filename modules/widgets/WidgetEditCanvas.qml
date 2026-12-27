import QtQuick
import qs.services
import "../../services/widgets/WidgetLayoutMath.js" as WM

// WidgetEditCanvas — the display-sized surface the desktop widgets sit on. While editing it dims the desktop a little,
// shows the grid and the snap guides, and owns the keys: arrows move (Alt: resize, Shift: 1 px), Tab / Shift+Tab pick a
// widget, Delete removes, Ctrl+D copies, Ctrl+Z / Ctrl+Shift+Z undo and redo, Escape deselects and then closes.
FocusScope {
    id: canvas
    required property bool editing
    required property string outputName
    required property var bounds
    required property var items
    property real guideX: NaN
    property real guideY: NaN
    readonly property bool dragging: WidgetLayoutService.moving
    readonly property var picked: items.find(w => w && WidgetLayoutService.isSelected(outputName, w.id)) || null
    focus: editing
    onEditingChanged: if (editing) forceActiveFocus()

    Keys.onPressed: e => {
        if (!editing) return
        if (e.key === Qt.Key_Escape) {
            if (picked) WidgetLayoutService.selectedId = ""; else WidgetLayoutService.editMode = false
            e.accepted = true
            return
        }
        if (EditHistory.handleKey(e)) return
        const w = picked
        if (!w) return
        const id = w.id, out = outputName
        if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) { WidgetLayoutService.remove(out, id); canvas.forceActiveFocus(); e.accepted = true; return }
        if (e.key === Qt.Key_D && (e.modifiers & Qt.ControlModifier)) { WidgetLayoutService.duplicate(out, id, bounds); e.accepted = true; return }
        const dx = Number(e.key === Qt.Key_Right) - Number(e.key === Qt.Key_Left), dy = Number(e.key === Qt.Key_Down) - Number(e.key === Qt.Key_Up)
        if (!dx && !dy) return
        const step = (e.modifiers & Qt.ShiftModifier) ? 1 : WM.GRID
        WidgetLayoutService.update(out, id, (e.modifiers & Qt.AltModifier) ? FrameDock.asSaved(w, FrameDock.edgeOf(out, id), { w: w.w + dx * step, h: w.h + dy * step })
                                                                          : FrameDock.nudge(out, w, dx * step, dy * step), bounds)
        e.accepted = true
    }

    Rectangle { anchors.fill: parent; visible: canvas.editing; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35) }
    Image {   // a dot every second grid step, tiled by the renderer
        anchors.fill: parent
        visible: canvas.editing
        opacity: canvas.dragging ? 0.5 : 0.22
        fillMode: Image.Tile
        horizontalAlignment: Image.AlignLeft; verticalAlignment: Image.AlignTop
        sourceSize: Qt.size(WM.GRID * 2, WM.GRID * 2)
        source: canvas.editing ? "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32'><rect width='1' height='1' fill='"
            + encodeURIComponent(String(Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 1))) + "'/></svg>" : ""
        Accessible.ignored: true
    }
    MouseArea { anchors.fill: parent; enabled: canvas.editing; onPressed: { WidgetLayoutService.selectedId = ""; canvas.forceActiveFocus() } }   // empty desktop deselects
    Rectangle { visible: isFinite(canvas.guideX); x: Math.min(canvas.width - 1, canvas.guideX); width: 1; height: parent.height; color: Theme.signal; opacity: 0.8; z: 20 }
    Rectangle { visible: isFinite(canvas.guideY); y: Math.min(canvas.height - 1, canvas.guideY); height: 1; width: parent.width; color: Theme.signal; opacity: 0.8; z: 20 }
}
