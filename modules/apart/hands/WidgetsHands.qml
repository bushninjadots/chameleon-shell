pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../../services/widgets/WidgetLayoutMath.js" as WM

// WidgetsHands — on the open Widgets layer: carry a widget where you want it, put it on the shelf underneath, or take one from there.
Item {
    id: root
    required property var sheet
    required property string output
    required property var items
    readonly property var bounds: WidgetLayoutService.focusedBounds
    property string moving: ""             // the widget you hold, and where it would lie
    property point to: Qt.point(0, 0)
    property point off: Qt.point(0, 0)     // where in it you took it
    function named(t) { return WM.specFor(t).label }
    function snap(v) { return Math.round(v / 8) * 8 }
    function done(p) {
        const key = hold.key, away = p.y > root.height
        if (key.startsWith("new:")) {
            if (away) return
            const had = root.items.map(w => w.id), sp = WM.specFor(key.slice(4))
            WidgetLayoutService.add(root.output, key.slice(4), root.bounds)
            const it = WidgetLayoutService.widgetsFor(root.output).find(w => !had.includes(w.id))
            if (it) WidgetLayoutService.update(root.output, it.id, { x: snap(p.x - (it.w || sp.w) / 2), y: snap(p.y - (it.h || sp.h) / 2) }, root.bounds)
        } else if (away) WidgetLayoutService.remove(root.output, key)
        else WidgetLayoutService.update(root.output, key, { x: snap(p.x - off.x), y: snap(p.y - off.y) }, root.bounds)
    }
    Carry {
        id: hold
        px: root.sheet.px
        onOver: p => {
            off = p.y > root.height
            says = key.startsWith("new:") ? off ? qsTr("Carry it onto the desktop") : qsTr("Let go to put it here") : off ? qsTr("Let go to put it away") : ""
            if (!key.startsWith("new:")) { root.to = Qt.point(root.snap(p.x - root.off.x), root.snap(p.y - root.off.y)); root.moving = key }
        }
        onDropped: p => root.done(p)
        onOnChanged: if (!on) root.moving = ""
    }
    Repeater {
        model: root.items
        Item {
            id: one
            required property var modelData
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: root.named(modelData.type)
            Accessible.description: qsTr("Arrow keys move it, Delete puts it away")
            function nudge(dx, dy) { WidgetLayoutService.update(root.output, modelData.id, { x: modelData.x + dx, y: modelData.y + dy }, root.bounds) }
            Keys.onLeftPressed: nudge(-8, 0)
            Keys.onRightPressed: nudge(8, 0)
            Keys.onUpPressed: nudge(0, -8)
            Keys.onDownPressed: nudge(0, 8)
            Keys.onDeletePressed: WidgetLayoutService.remove(root.output, modelData.id)
            Rectangle {
                anchors.fill: parent; anchors.margins: -4 * root.sheet.px
                visible: hand.containsMouse || one.activeFocus || hand.mine
                color: "transparent"; radius: Theme.corner(10); antialiasing: true
                border.width: 1.5 * root.sheet.px; border.color: Theme.signal
                opacity: hand.mine ? 0.35 : 1
            }
            Holder {
                id: hand
                anchors.fill: parent
                carry: hold; key: one.modelData.id; label: root.named(one.modelData.type)
                Accessible.ignored: true
                onPressed: e => root.off = Qt.point(e.x, e.y)
                onPicked: one.forceActiveFocus()
            }
        }
    }
    Shelf {
        room: root.sheet.under - 14
        y: root.height + 14 * root.sheet.px; width: root.width
        carry: hold; px: root.sheet.px
        title: qsTr("Carry a widget anywhere, or down here to put it away. More to put on the desktop:")
        things: Object.keys(WM.CATALOG).filter(t => !root.items.some(w => w.type === t)).map(t => ({ k: "new:" + t, t: WM.CATALOG[t].label }))
        onPicked: k => WidgetLayoutService.add(root.output, k.slice(4), root.bounds)
    }
}
