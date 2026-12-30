pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../bar/BarGeometry.js" as BarGeometry
import "../ApartMath.js" as AM

// MiniBar — the top or bottom bar as it stands: its shape, height and gap, and its modules (MiniModule) in their places.
Item {
    id: bar
    required property string barId
    required property real stageW
    required property real stageH
    property var carry: null              // hands/Carry.qml: its modules can be picked up
    readonly property bool pulls: !themed
    // where on this bar a point is (its own pixels), or null: { section, at }
    function spot(p, key, reach) {
        if (themed || p.x < 0 || p.x > width || p.y < -reach / grow || p.y > height + reach / grow) return null
        const mids = {}
        ;["left", "center", "right"].forEach((s, i) => mids[s] = parts.itemAt(i) ? parts.itemAt(i).mids(key) : [])
        return AM.slot(["left", "center", "right"], mids, p.x, width)
    }
    property real want: 1                 // drawn larger while its layer lies open, as far as its modules leave room
    readonly property real need: parts.need
    property real grow: Math.min(want, Math.max(1, stageW / Math.max(1, need)))
    Behavior on grow { NumberAnimation { duration: Theme.animMs(420); easing.type: Easing.InOutCubic } }
    readonly property bool below: barId === "bottom"
    readonly property var cfg: ShellState.bar(barId)
    readonly property bool framed: ShellState.barInFrame(barId)
    readonly property var m: BarGeometry.metrics(cfg, below, {}, framed)
    readonly property bool themed: !below && ((ShellState.layout || {}).barStyle || "classic") !== "classic"
    readonly property real rim: framed ? 0 : ShellState.bezelWidth
    readonly property bool flush: framed || m.attach === "flush" || m.shape === "full"
    readonly property real inset: flush ? 0 : m.inset
    readonly property bool single: themed || m.shape === "pill" || m.shape === "full" || m.shape === "cutout"
    readonly property bool bare: !themed && (m.shape === "frameless" || m.shape === "notch")
    readonly property var secs: themed ? ({ left: ["workspaces"], center: ["clock"], right: ["net", "volume"] }) : cfg
    readonly property int count: (secs.left || []).length + (secs.center || []).length + (secs.right || []).length
    visible: themed || (m.active && count > 0)
    x: rim + (flush ? 0 : Math.max(2, m.inset))
    width: (stageW - 2 * x) / grow
    height: m.height
    y: below ? stageH - rim - inset - height * grow : rim + inset * (grow > 1 ? grow : 1)
    transformOrigin: Item.TopLeft
    scale: grow

    component Chassis: AdaptiveContainer { barId: bar.barId; onBar: true; edge: bar.barId; clip: false }
    Loader {
        active: bar.single
        x: bar.m.shape === "pill" ? bar.width * 0.02 : 0; width: bar.width - 2 * x; height: bar.height
        sourceComponent: Chassis { shapeOverride: bar.m.shape === "pill" ? "pill" : "inherit" }
    }
    Repeater {
        id: parts
        property real need: 0             // both sides as wide as the wider one, and the middle
        function measure() { const w = [0, 1, 2].map(i => itemAt(i) && itemAt(i).visible ? itemAt(i).width : 0); need = 2 * Math.max(w[0], w[2]) + w[1] + 40 }
        model: ["left", "center", "right"]
        Item {
            id: sec
            required property string modelData
            readonly property var keys: bar.secs[modelData] || []
            readonly property real pad: bar.single ? 14 : 10
            visible: keys.length > 0
            function mids(but) { const out = []; for (let i = 0; i < mods.count; i++) { const m = mods.itemAt(i); if (m && m.key !== but) out.push(x + row.x + m.x + m.width / 2) } return out }
            onWidthChanged: parts.measure()
            width: row.implicitWidth + 2 * pad; height: bar.height
            x: modelData === "left" ? 0 : modelData === "right" ? bar.width - width : (bar.width - width) / 2
            Loader {
                anchors.fill: parent
                active: !bar.single && (!bar.bare || (bar.m.shape === "notch" && sec.modelData === "center"))
                sourceComponent: Chassis {}
            }
            Row {
                id: row
                x: sec.pad; height: parent.height; spacing: Math.max(8, Number(bar.cfg.islandGap) || 8)
                Repeater { id: mods; model: sec.keys; MiniModule { required property var modelData; carry: bar.themed ? null : bar.carry; key: String(modelData); room: bar.height } }
            }
        }
    }
}
