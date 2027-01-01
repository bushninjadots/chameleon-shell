pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../bar/BarGeometry.js" as BarGeometry
import "../../bar/NotchFit.js" as NotchFit
import "../../bar/PrismMath.js" as PM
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
        if (themed || rolls || p.x < 0 || p.x > width || p.y < -reach / grow || p.y > height + reach / grow) return null
        const mids = {}
        ;["left", "center", "right"].forEach((s, i) => mids[s] = parts.itemAt(i) ? parts.itemAt(i).mids(key) : [])
        return AM.slot(["left", "center", "right"], mids, p.x, width)
    }
    property real want: 1                 // drawn larger while its layer lies open, as far as its modules leave room
    readonly property real need: parts.need
    property real grow: framed ? 1 : Math.min(want, Math.max(1, stageW / Math.max(1, need, bayNeed)))     // in the frame it is as large as the frame
    Behavior on grow { NumberAnimation { duration: Theme.animMs(420); easing.type: Easing.InOutCubic } }
    readonly property bool below: barId === "bottom"
    readonly property var cfg: ShellState.bar(barId)
    opacity: !themed && BarGeometry.hidesAway(cfg) ? 0.4 : 1          // hidden until you point at its edge (Auto-hide)
    readonly property bool framed: ShellState.barInFrame(barId)
    readonly property var m: BarGeometry.metrics(cfg, below, {}, framed)
    readonly property bool themed: !below && ((ShellState.layout || {}).barStyle || "classic") !== "classic"
    readonly property real rim: framed ? 0 : ShellState.bezelWidth
    readonly property bool flush: framed || m.attach === "flush" || m.shape === "full"
    readonly property real inset: flush ? 0 : m.inset
    readonly property bool single: themed || m.single
    readonly property bool bare: framed || !themed && m.shape === "frameless"
    readonly property bool rolls: !themed && !below && (cfg.prism || {}).enabled === true && !m.pillMode       // its islands are blocks that turn: the side in front is drawn
    readonly property bool wings: rolls && cfg.prism.layout === "wings"
    readonly property var bays: themed ? [] : ShellState.barNotches(barId)
    readonly property real depth: bays.reduce((most, n) => Math.max(most, n.depth), 0)
    readonly property real bayNeed: bays.reduce((sum, n) => sum + n.width + 40, 0)
    function front(faces, own) { return (faces[PM.mod(Math.round(Number((own || {}).home) || 0), faces.length)] || {}).keys || [] }
    readonly property var secs: themed ? ({ left: ["workspaces"], center: ["clock"], right: ["net", "volume"] }) : !rolls ? cfg : {
        left: wings ? front(PM.wingsFor(cfg.prism, cfg.left, cfg.right, PM.cornerKeys(ShellState.layout.corners)).left, (cfg.prism.wings || {}).left) : cfg.left,
        center: front(PM.centerFaces(cfg.prism), cfg.prism),
        right: wings ? front(PM.wingsFor(cfg.prism, cfg.left, cfg.right, PM.cornerKeys(ShellState.layout.corners)).right, (cfg.prism.wings || {}).right) : cfg.right }
    readonly property int count: (secs.left || []).length + (secs.center || []).length + (secs.right || []).length + bays.reduce((sum, n) => sum + (n.modules || []).length, 0)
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
        x: bar.m.shape === "pill" ? bar.width * 0.02 : 0; width: bar.width - 2 * x; height: bar.height + bar.depth; y: bar.below ? -bar.depth : 0
        sourceComponent: Chassis { shapeOverride: bar.m.shape === "pill" ? "pill" : "inherit"; notches: bar.bays }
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
            readonly property real pad: bar.rolls ? Math.max(8, Number(bar.cfg.prism.pad) || 14) : bar.single ? 14 : 10
            visible: keys.length > 0
            opacity: bar.themed || BarGeometry.sectionPinned((bar.cfg.reveal || {}).mode || "all", modelData) ? 1 : 0.22      // hidden until you ask for it (Auto-hide)
            function mids(but) { const out = []; for (let i = 0; i < mods.count; i++) { const m = mods.itemAt(i); if (m && m.key !== but) out.push(x + row.x + m.x + m.width / 2) } return out }
            onWidthChanged: parts.measure()
            width: row.implicitWidth + 2 * pad; height: bar.height
            readonly property var tab: bar.tabs.length === bar.used.length ? bar.tabs[bar.used.indexOf(modelData)] || null : null
            x: tab ? (tab.x0 + tab.x1 - width) / 2 - bar.x : modelData === "left" ? 0 : modelData === "right" ? bar.width - width : (bar.width - width) / 2
            y: modelData === "center" ? BarGeometry.centerSeat(bar.bays, bar.bays, [], bar.width, width, bar.below) : 0
            Loader {
                anchors.fill: parent
                active: !bar.single && !bar.bare
                sourceComponent: Chassis { corners: bar.rolls && bar.flush && (bar.wings || sec.modelData === "center") ? BarGeometry.wingCorners(sec.modelData, bar.below, bar.cfg.prism.slant, height) : null }
            }
            Row {
                id: row
                x: sec.pad; height: parent.height; spacing: 8
                Repeater { id: mods; model: sec.keys; MiniModule { required property var modelData; carry: bar.themed || bar.rolls ? null : bar.carry; key: String(modelData); room: bar.height; paper: bar.themed ? null : paper; section: sec.modelData } }
            }
        }
    }
    Repeater {       // what hangs in its notches
        model: bar.bays
        Row {
            id: bay
            required property var modelData
            required property int index
            readonly property var fit: NotchFit.content(modelData, bar.width, bar.height, implicitWidth, 24, bar.below)
            x: fit.bay.x0 + (fit.bay.x1 - fit.bay.x0 - width) / 2
            y: bar.below ? fit.y - bar.depth : fit.y
            height: 24; spacing: 8
            Repeater { model: bay.modelData.modules || []; MiniModule { required property var modelData; carry: bar.carry; key: String(modelData); room: 24; paper: paper; section: "notch" + bay.index } }
        }
    }
}
