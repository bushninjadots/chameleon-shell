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
    required property var ids                // the same widgets by id: moving one must not make them all anew
    property int hanging: 0                // how many hang from the screen frame instead
    readonly property var bounds: WidgetLayoutService.boundsFor(output)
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
        model: root.ids
        Item {
            id: one
            required property string modelData
            readonly property var w: root.items.find(i => i.id === modelData) || ({ x: 0, y: 0, w: 0, h: 0, type: "clock" })
            x: w.x; y: w.y; width: w.w; height: w.h
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: root.named(w.type)
            Accessible.description: qsTr("Arrow keys move it, Delete puts it away")
            function nudge(dx, dy) { WidgetLayoutService.update(root.output, modelData, { x: w.x + dx, y: w.y + dy }, root.bounds) }
            Keys.onLeftPressed: nudge(-8, 0)
            Keys.onRightPressed: nudge(8, 0)
            Keys.onUpPressed: nudge(0, -8)
            Keys.onDownPressed: nudge(0, 8)
            Keys.onDeletePressed: WidgetLayoutService.remove(root.output, modelData)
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
                carry: hold; key: one.modelData; label: root.named(one.w.type)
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
        title: root.hanging === 0 ? qsTr("Carry a widget anywhere, or down here to put it away. More to put on the desktop:")
            : root.items.length === 0 ? qsTr("Your widgets hang from the screen frame, not from here. More to add:") : qsTr("Some widgets hang from the screen frame and are not shown here. More to add:")
        things: Object.keys(WM.CATALOG).filter(t => !WidgetLayoutService.widgetsFor(root.output).some(w => w.type === t)).map(t => ({ k: "new:" + t, t: WM.CATALOG[t].label }))
        onPicked: k => WidgetLayoutService.add(root.output, k.slice(4), root.bounds)
    }
}
