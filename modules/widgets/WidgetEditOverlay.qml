pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/widgets/WidgetLayoutMath.js" as WM
import "../../components/PlainWords.js" as Plain

// WidgetEditOverlay — a WidgetFrame's edit chrome (only while editing). Every widget: drag to move, with an outline and
// name tag on hover. The selected one also gets eight resize handles and, beside it, one panel: its options
// (WidgetInspector), or the Visual picker / Shape panel opened from there. Nothing is drawn over the widget itself, so
// it looks the same as on the desktop. Keys live on the canvas (WidgetEditCanvas). Writes go through WidgetLayoutService.
Item {
    id: overlay
    required property var host            // WidgetFrame
    readonly property bool previewOpen: visPicker.open || shapePanel.open
    readonly property bool hovered: mover.containsMouse
    readonly property string label: host.spec.label
    property bool busy: false             // a drag or resize is running: panels step aside, the tag shows numbers
    onBusyChanged: WidgetLayoutService.moving = busy
    Component.onDestruction: if (busy) WidgetLayoutService.moving = false
    anchors.fill: parent
    visible: host.editing
    z: 10

    // live geometry while dragging; the saved widget is only written on release
    property bool resized: false
    function preview(r) { busy = true; host.x = r.x; host.y = r.y; host.width = r.w; host.height = r.h }
    function restore() {
        host.x = Qt.binding(() => overlay.host.widgetData.x)
        host.y = Qt.binding(() => overlay.host.widgetData.y)
        host.width = Qt.binding(() => overlay.host.widgetData.w)
        host.height = Qt.binding(() => overlay.host.widgetData.h)
        host.guidesChanged(NaN, NaN)
        busy = false
        resized = false
    }
    function commit() {
        if (!busy) return   // a click selects; only a real drag writes
        const at = { x: host.x, y: host.y, w: host.width, h: host.height }
        const patch = resized ? (FrameDock.docking ? FrameDock.resized(host.widgetData) : at) : FrameDock.dropped(mover.saved, at)
        restore()
        WidgetLayoutService.update(host.outputName, host.widgetData.id, patch, host.bounds)
        FrameDock.done()
    }
    function openVisuals() { if (["lyrics", "games", "week", "songs", "wiki"].includes(host.widgetData.type)) return; shapePanel.close(); visPicker.show() }
    function openShape() { visPicker.discard(); shapePanel.show() }
    // closing a panel hands the keyboard back to the canvas, so Escape and the arrows keep working
    onPreviewOpenChanged: if (!previewOpen && host.selected && host.parent) host.parent.forceActiveFocus()

    function spot(w, h) {
        const p = WM.placePanel({ x: host.x, y: host.y, w: host.width, h: host.height }, w, h, host.bounds, host.avoid)
        return Qt.point(p.x - host.x, p.y - host.y)
    }

    MouseArea {
        id: mover
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        activeFocusOnTab: true
        onActiveFocusChanged: if (activeFocus) WidgetLayoutService.select(overlay.host.outputName, overlay.host.widgetData.id)
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("%1 widget").arg(overlay.label)
        Accessible.description: qsTr("Arrows move it, Alt and arrows resize it, Delete removes it")
        Accessible.onPressAction: forceActiveFocus()
        property point start
        property point from
        property var saved: null          // as it is on the desktop: in the frame it may have another size
        onPressed: m => {
            forceActiveFocus(Qt.MouseFocusReason)
            WidgetLayoutService.select(overlay.host.outputName, overlay.host.widgetData.id)
            start = mapToItem(overlay.host.parent, m.x, m.y)
            const h = overlay.host
            saved = WidgetLayoutService.widgetsFor(h.outputName).find(w => w.id === h.widgetData.id) ?? h.widgetData
            // the pointer keeps its place on the widget when it goes back to its own size
            from = Qt.point(start.x - (start.x - h.x) * saved.w / h.width, start.y - (start.y - h.y) * saved.h / h.height)
        }
        onPositionChanged: m => {
            if (!pressed) return
            const h = overlay.host, pt = mapToItem(h.parent, m.x, m.y)
            if (!overlay.busy && Math.hypot(pt.x - start.x, pt.y - start.y) < 4) return
            twice = false      // a drag, not a double-click
            const raw = { id: saved.id, x: from.x + pt.x - start.x, y: from.y + pt.y - start.y, w: saved.w, h: saved.h, px: pt.x, py: pt.y }
            const free = Boolean(m.modifiers & Qt.ShiftModifier), seat = FrameDock.drag(h.outputName, saved, raw, free)
            if (seat) { overlay.preview(seat); h.guidesChanged(NaN, NaN); return }
            const sn = free ? { x: raw.x, y: raw.y, guideX: NaN, guideY: NaN } : WM.snapToSiblings(raw, h.siblings, 10, h.bounds)
            overlay.preview(WM.clampRect({ x: sn.x, y: sn.y, w: saved.w, h: saved.h }, h.bounds, h.spec))
            h.guidesChanged(sn.guideX, sn.guideY)
        }
        onCanceled: { twice = false; overlay.restore(); FrameDock.done() }
        property bool twice: false
        onDoubleClicked: twice = true       // opened on release: this press still takes the focus, which would close it
        onReleased: { overlay.commit(); if (twice) overlay.openVisuals(); twice = false }
    }

    Rectangle {   // outline, just outside the widget; at rest only a widget with no frame of its own needs one
        visible: overlay.host.selected || overlay.hovered || overlay.host.isFrameless && !overlay.host.hung
        anchors { fill: parent; margins: -3 }
        color: "transparent"
        radius: Theme.corner(11)
        border.width: overlay.host.selected ? 2 : 1
        border.color: overlay.host.selected ? Theme.signal : overlay.hovered ? Theme.text : Theme.textSecondary
        opacity: overlay.host.selected || overlay.hovered ? 1 : 0.4
    }

    Rectangle {   // name tag: above the widget, or tucked inside its top edge at the top of the display
        id: tag
        visible: overlay.host.selected || overlay.hovered
        readonly property bool above: overlay.host.y - height - 8 >= 0
        x: -3; y: above ? -height - 7 : 4
        width: tagText.implicitWidth + 14; height: 20; radius: Theme.corner(5)
        color: overlay.host.selected ? Theme.signal : Theme.surface
        border.width: overlay.host.selected ? 0 : 1; border.color: Theme.outline
        Text {
            id: tagText
            anchors.centerIn: parent
            text: overlay.busy && overlay.host.hung ? qsTr("IN THE FRAME") : overlay.busy ? qsTr("%1 × %2  at  %3, %4").arg(Math.round(overlay.host.width)).arg(Math.round(overlay.host.height))
                                     .arg(Math.round(overlay.host.x)).arg(Math.round(overlay.host.y))
                               : Plain.say(overlay.label.toUpperCase())
            color: overlay.host.selected ? Theme.base : Theme.text
            font { family: Theme.fontMono; pixelSize: Theme.sizeRead; weight: Font.Bold }
        }
    }

    Repeater {
        model: overlay.host.selected && !(overlay.host.hung && overlay.host.widgetData.style === "heart") ? [[0, -1], [0, 1], [-1, 0], [1, 0], [-1, -1], [1, -1], [-1, 1], [1, 1]] : []   // corners last: they win where areas meet
        WidgetResizeHandle {
            required property var modelData
            overlay: overlay
            ex: modelData[0]; ey: modelData[1]
        }
    }

    Loader {
        id: options
        active: overlay.visible && overlay.host.selected && !overlay.previewOpen
        visible: !overlay.busy
        readonly property point at: item ? overlay.spot(item.width, item.height) : Qt.point(0, 0)
        x: at.x; y: at.y; z: 2
        sourceComponent: WidgetInspector { host: overlay.host; onVisualsAsked: overlay.openVisuals(); onShapeAsked: overlay.openShape() }
    }

    VisShapePanel {   // visualiser widgets: bars / thickness / lean / bend / caps
        id: shapePanel
        host: overlay.host
        readonly property point at: overlay.spot(width, height)
        x: at.x; y: at.y; z: 2
    }

    WidgetVisualPicker {   // beside the widget, so the draft preview stays visible
        id: visPicker
        host: overlay.host
        visualCtx: overlay.host.visualContext
        readonly property point at: overlay.spot(width, height)
        x: at.x; y: at.y; z: 2
    }
}
