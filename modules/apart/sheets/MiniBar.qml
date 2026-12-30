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
    property string output: ""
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
    property real grow: framed ? 1 : Math.min(want, Math.max(1, stageW / Math.max(1, need)))     // in the frame it is as large as the frame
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
    readonly property bool bare: framed || !themed && (m.shape === "frameless" || m.shape === "notch")
    readonly property var secs: themed ? ({ left: ["workspaces"], center: ["clock"], right: ["net", "volume"] }) : cfg
    readonly property int count: (secs.left || []).length + (secs.center || []).length + (secs.right || []).length
    visible: themed || (m.active && count > 0)
    x: rim + (flush ? 0 : Math.max(2, m.inset))
    width: (stageW - 2 * x) / grow
    height: m.height
    y: below ? stageH - rim - inset - height * grow : rim + inset * (grow > 1 ? grow : 1)
    transformOrigin: Item.TopLeft
    readonly property var tabs: ShellState.frameModeOf(barId) === "tabs" ? (Ui.frameTabs[output + ":" + barId] || []).slice().sort((a, b) => a.x0 - b.x0) : []     // the frame's own tabs: its modules lie in them
    readonly property var used: ["left", "center", "right"].filter(s => (secs[s] || []).length > 0)
    PaperBar { id: paper; output: bar.output; barId: bar.barId; barH: bar.height }
    scale: grow

    component Chassis: AdaptiveContainer { barId: bar.barId; onBar: true; edge: bar.barId; clip: false }
    Loader {
        active: bar.single && !bar.framed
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
            opacity: bar.themed || BarGeometry.sectionPinned((bar.cfg.reveal || {}).mode || "all", modelData) ? 1 : 0.22      // hidden until you ask for it (Auto-hide)
            function mids(but) { const out = []; for (let i = 0; i < mods.count; i++) { const m = mods.itemAt(i); if (m && m.key !== but) out.push(x + row.x + m.x + m.width / 2) } return out }
            onWidthChanged: parts.measure()
            width: row.implicitWidth + 2 * pad; height: bar.height
            readonly property var tab: bar.tabs.length === bar.used.length ? bar.tabs[bar.used.indexOf(modelData)] || null : null
            x: tab ? (tab.x0 + tab.x1 - width) / 2 - bar.x : modelData === "left" ? 0 : modelData === "right" ? bar.width - width : (bar.width - width) / 2
            Loader {
                anchors.fill: parent
                active: !bar.single && !bar.framed && (!bar.bare || (bar.m.shape === "notch" && sec.modelData === "center"))
                sourceComponent: Chassis {}
            }
            Row {
                id: row
                x: sec.pad; height: parent.height; spacing: 8
                Repeater { id: mods; model: sec.keys; MiniModule { required property var modelData; carry: bar.themed ? null : bar.carry; key: String(modelData); room: bar.height; paper: bar.themed ? null : paper; section: sec.modelData } }
            }
        }
    }
}
