pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../bar/ModuleCatalog.js" as Catalog
import "../ApartMath.js" as AM

// BarHands — on the open Bar layer: pull a bar thicker or away from the edge, carry its modules to another place or off it,
// and take new ones from the shelf underneath.
Item {
    id: root
    required property var sheet
    required property var bars             // [{ id, item }]: MiniBar, MiniRail
    readonly property alias carry: hold
    readonly property var where: ({ top: qsTr("top bar"), bottom: qsTr("bottom bar"), left: qsTr("left bar"), right: qsTr("right bar") })
    readonly property var side: ({ left: qsTr("On the left of the %1"), center: qsTr("In the middle of the %1"), right: qsTr("On the right of the %1"), top: qsTr("At the top of the %1"), bottom: qsTr("At the bottom of the %1") })
    function named(k) { return AM.sentence(Catalog.label(k.split("_")[0])) }
    // the bar, section and place under a point of the sheet, or null
    function target(p) {
        for (const b of bars) {
            if (!b.item || !b.item.visible) continue
            const s = b.item.spot(mapToItem(b.item, p.x, p.y), hold.key, 44 * sheet.px)
            if (s) return { kind: "bar", barId: b.id, section: s.section, at: s.at }
        }
        return null
    }
    function put(key, t) { ShellState.editLayout(L => Catalog.moveModuleAnywhere(L, key, t, t ? t.at : undefined)) }        // units-check: allow (places a module, no value of its own)
    function add(key) {
        const b = bars.find(x => x.item && x.item.visible)
        if (b) put(key, { kind: "bar", barId: b.id, section: b.id === "top" || b.id === "bottom" ? "right" : "bottom", at: 0 })
    }
    Carry {
        id: hold
        px: root.sheet.px
        readonly property bool known: key !== "" && Catalog.isShown(ShellState.layout, key)
        onOver: p => { const t = root.target(p); off = !t; says = t ? root.side[t.section].arg(root.where[t.barId]) : known ? qsTr("Let go: off the bar") : qsTr("Not on a bar yet") }
        onDropped: p => { const t = root.target(p); if (t || known) root.put(key, t) }
    }
    Repeater {
        model: root.bars.filter(b => b.item && b.item.pulls)
        Item {
            id: one
            required property var modelData
            readonly property var bar: modelData.item
            readonly property int down: bar.below ? -1 : 1
            readonly property string path: "bars." + modelData.id + "."
            visible: bar.visible
            Grip {
                name: one.bar.below ? qsTr("Bottom bar, height") : qsTr("Top bar, height")
                px: root.sheet.px; sayBelow: !one.bar.below
                from: one.bar.below ? 18 : 22; to: 46; value: one.bar.m.height
                along: Qt.point(0, one.down * one.bar.grow)
                x: root.width * 0.3 - width / 2; y: (one.bar.below ? one.bar.y : one.bar.y + one.bar.height * one.bar.grow) - height / 2
                onMoved: v => ShellState.set("layout", one.path + "height", v)
            }
            Grip {
                name: one.bar.below ? qsTr("Bottom bar, gap") : qsTr("Top bar, gap")
                visible: !one.bar.flush && ShellState.frameModeOf(one.modelData.id) !== "fused"
                px: root.sheet.px; sayBelow: !one.bar.below
                from: 0; to: 24; value: Number(one.bar.cfg.gapsOut ?? 6)
                along: Qt.point(0, one.down * one.bar.grow)
                x: root.width * 0.7 - width / 2; y: (one.bar.below ? one.bar.y + one.bar.height * one.bar.grow : one.bar.y) - height / 2
                onMoved: v => ShellState.set("layout", one.path + "gapsOut", v)
            }
        }
    }
    readonly property bool fixed: !["tl", "tr", "bl", "br"].some(c => ((ShellState.layout.corners || {})[c] || []).length > 0) && !bars.some(b => b.item && b.item.visible && b.item.pulls !== undefined && !b.item.themed)     // only a finished bar, which arranges itself
    Text {
        visible: root.fixed && root.sheet.under >= 40
        y: root.height + 14 * root.sheet.px
        textFormat: Text.PlainText
        width: parent.width; wrapMode: Text.Wrap
        text: qsTr("This bar comes finished, so nothing on it can be moved by hand. Its choices are in the words.")
        color: Theme.textSecondary
        font { family: Theme.font; pixelSize: Math.round(Theme.sizeText * root.sheet.px) }
    }
    Shelf {
        parent: root.sheet.stage.shelfRoom; width: parent ? parent.width : 0
        room: root.fixed ? 0 : root.sheet.under - 14
        carry: hold
        title: qsTr("Carry a module to where you want it, or off the bar. These are not on it yet:")
        things: Catalog.keys().filter(k => !Catalog.isShown(ShellState.layout, k)).map(k => ({ k: k, t: root.named(k) }))
        onPicked: k => root.add(k)
    }
}
