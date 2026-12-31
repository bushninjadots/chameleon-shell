pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../components/CornerShapes.js" as Shapes

// CornerPieces — the modules of one corner piece and where each of them sits (CornerShapes.layout). Used by the piece on the
// screen (CornerDock) and by its picture in Settings (MiniCorner).
Item {
    id: pieces
    required property var barWin
    required property string cornerId
    required property var keys
    required property string kind
    property real gap: 8
    readonly property bool isRight: cornerId[1] === "r"
    readonly property bool isBottom: cornerId[0] === "b"
    // Measured from the modules themselves; a folded one (no battery, silence) takes no place. Kept, not bound: the place
    // a module gets can change its width again.
    property var sizes: []
    function measure() {
        if (grown) return           // on their way: measured again when the panel has closed
        const out = []
        for (let i = 0; i < slots.count; i++) {
            const it = slots.itemAt(i)
            out.push(!it || it.contextHidden || (it.implicitWidth <= 0.5 && !Ui.editMode) ? null
                : { w: it.cell && it.implicitWidth === it.cell.w ? Shapes.CELL : it.implicitWidth, h: it.implicitHeight })
        }
        if (JSON.stringify(out) !== JSON.stringify(sizes)) sizes = out
    }
    readonly property var live: sizes.map((s, i) => s && i < keys.length ? i : -1).filter(i => i >= 0)
    readonly property int hubAt: Shapes.hubIndex(keys)
    readonly property int hub: live.indexOf(hubAt) >= 0 ? hubAt : live.length ? live[0] : -1
    readonly property var cells: live.filter(i => i !== hub)
    readonly property var plan: {
        const size = i => sizes[i] || { w: 0, h: 0 }
        return Shapes.layout(kind, cells.map(size), hub >= 0 ? size(hub) : { w: 0, h: 0 }, gap)
    }
    // the piece while it opens into its panel (CornerBloom): the same places, on their way into the row
    property var grown: null
    readonly property var now: grown || plan
    onGrownChanged: if (!grown) Qt.callLater(measure)
    function slotAt(i) { return slots.itemAt(i) }

    Repeater {
        id: slots
        model: pieces.keys
        onItemAdded: Qt.callLater(pieces.measure)
        onItemRemoved: Qt.callLater(pieces.measure)
        BarModuleSlot {
            id: slot
            required property string modelData
            required property int index
            readonly property bool isHub: index === pieces.hub
            readonly property int nth: pieces.cells.indexOf(index)
            readonly property var spot: isHub ? pieces.now.hub : nth >= 0 ? pieces.now.at[nth] || null : null
            readonly property var mid: spot ? Shapes.place(pieces.now, pieces.cornerId, spot) : { x: 0, y: 0 }
            readonly property bool faced: isHub && Shapes.faces.indexOf(modelData) >= 0
            readonly property real cellW: spot && spot.w ? spot.w : isHub ? 40 : Shapes.CELL
            readonly property real cellCut: spot && spot.cut ? spot.cut : 0
            readonly property string cutAt: (pieces.isBottom ? "t" : "b") + (pieces.isRight ? "l" : "r")
            barWin: pieces.barWin; key: modelData; section: pieces.cornerId
            // an island's hub lies down: there the workspaces keep their row of numbers
            face: !faced ? "" : pieces.kind !== "island" ? "hub" : modelData === "workspaces" ? "" : "wide"
            forceVertical: !faced
            cell: faced ? null : { w: cellW, h: isHub ? 40 : Shapes.CELL, round: pieces.kind === "quarter", corner: cellCut > 0 ? cutAt : "", cut: cellCut }
            onImplicitWidthChanged: Qt.callLater(pieces.measure)
            onImplicitHeightChanged: Qt.callLater(pieces.measure)
            onContextHiddenChanged: Qt.callLater(pieces.measure)
            readonly property bool gliding: pieces.barWin.bloom ? pieces.barWin.bloom.moving : false
            x: gliding ? mid.x - width / 2 : Math.round(mid.x - width / 2); y: gliding ? mid.y - height / 2 : Math.round(mid.y - height / 2)
        }
    }
    Connections { target: Ui; function onEditModeChanged() { Qt.callLater(pieces.measure) } }
}
