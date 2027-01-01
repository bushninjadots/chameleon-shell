import QtQuick
import qs.services
import qs.components

// TrayChip — one module in the add tray: click to add it, or drag it straight onto any bar, notch or corner (the same
// Ui drag a placed module uses, so the drop zones and the drop itself are shared).
Rectangle {
    id: chip
    required property var editor         // LiveBarEditor
    required property string moduleKey
    signal picked()
    readonly property bool lifted: Ui.drag !== null && Ui.drag.key === moduleKey
    width: caption.implicitWidth + 22; height: 26; radius: Theme.corner(5)
    color: ma.pressed ? Theme.surface : ma.containsMouse ? Theme.elevated : Theme.base
    border.width: 1; border.color: activeFocus ? Theme.signal : Theme.outline
    opacity: lifted ? 0.4 : 1
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Add %1").arg(caption.text)
    Accessible.onPressAction: picked()
    Keys.onReturnPressed: picked()
    Keys.onEnterPressed: picked()
    Keys.onSpacePressed: picked()
    ChamLabel {
        id: caption
        anchors.centerIn: parent
        text: chip.editor.labelOf(chip.moduleKey)
        color: ma.containsMouse || chip.activeFocus ? Theme.text : Theme.textSecondary
        font.pixelSize: Math.max(11, Theme.sizeRead); font.weight: Font.Medium
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: chip.lifted ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        property point start
        property bool moved: false
        function at(m) { const p = mapToItem(null, m.x, m.y), d = chip.editor.dockRectOn(chip.editor.screenNow); return Qt.point(d.x + p.x, d.y + p.y) }
        onPressed: m => { start = Qt.point(m.x, m.y); moved = false }
        onPositionChanged: m => {
            if (!pressed) return
            const p = at(m)
            if (!moved && Math.hypot(m.x - start.x, m.y - start.y) > 5) {
                moved = true
                Ui.startDrag({ key: chip.moduleKey, fromBar: "", fromSection: "", screen: chip.editor.screenNow, x: p.x, y: p.y, w: chip.width, h: chip.height })
            } else if (moved) Ui.updateDrag(p.x, p.y)
        }
        onReleased: m => {
            if (!moved) { chip.picked(); return }
            moved = false
            const p = at(m)
            Ui.updateDrag(p.x, p.y)
            Ui.finishDrag()
        }
        onCanceled: { if (moved) Ui.clearDrag(); moved = false }
    }
    Component.onDestruction: if (lifted) Ui.clearDrag()
}
