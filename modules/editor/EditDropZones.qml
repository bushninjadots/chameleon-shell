pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "../../components/CornerGeometry.js" as CornerGeometry
import "../bar/ModuleCatalog.js" as Catalog
import "./PerimeterDrag.js" as PDrag

// EditDropZones — where a dragged module can land (EditPerimeterOverlay, only while Ui.drag is set): three places on
// each edge, the four corners and the notch bays, the hovered one filled, and the module's ghost saying what a drop
// here does. The zones match PerimeterDrag.hitTarget's thirds.
Item {
    id: zones
    required property var ov             // EditPerimeterOverlay
    readonly property var hot: ov.hotTarget
    readonly property color hotFill: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18)
    readonly property bool toBin: Ui.drag !== null && Ui.drag.fromBar !== "" && ov.editor.overDock(Ui.drag)   // a module from the add list is not on a bar yet

    // "before NET" / "last": the order the drop gives, from the live slot positions
    function orderNote(t) {
        if (!t || t.kind !== "bar" || !Ui.drag) return ""
        const r = (Ui.barRects || {})[ov.outputName + ":" + t.barId]
        const slots = ((r && r.slots && r.slots[t.section]) || []).filter(s => s.key !== Ui.drag.key)
        if (!slots.length) return ""
        const i = PDrag.computeInsertIndex(slots, Ui.drag.key, Catalog.isVerticalBar(t.barId) ? Ui.drag.y : Ui.drag.x)
        return i < slots.length ? qsTr("before %1").arg(ov.editor.labelOf(slots[i].key)) : qsTr("after %1").arg(ov.editor.labelOf(slots[i - 1].key))
    }

    Repeater {
        model: Catalog.barIds
        Item {
            id: edge
            required property string modelData
            readonly property bool vert: Catalog.isVerticalBar(modelData)
            readonly property bool off: !zones.ov.onScreen(modelData)
            readonly property real len: vert ? zones.height : zones.width
            anchors.fill: parent
            Repeater {
                model: 3
                Rectangle {
                    id: cell
                    required property int index
                    readonly property string section: Catalog.sectionsFor(edge.modelData)[index]
                    readonly property bool isHot: zones.hot !== null && zones.hot.kind === "bar" && zones.hot.barId === edge.modelData && zones.hot.section === section
                    readonly property real a: [100, edge.len * 0.33 + 4, edge.len * 0.67 + 4][index]
                    readonly property real b: [edge.len * 0.33 - 4, edge.len * 0.67 - 4, edge.len - 100][index]
                    x: edge.vert ? (edge.modelData === "left" ? 4 : edge.width - 44) : a
                    y: edge.vert ? a : (edge.modelData === "top" ? 4 : edge.height - 44)
                    width: edge.vert ? 40 : b - a
                    height: edge.vert ? b - a : 40
                    radius: Theme.corner(8)
                    color: isHot ? zones.hotFill : edge.off ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88) : "transparent"
                    border.width: isHot ? 2 : 1
                    border.color: isHot ? Theme.signal : Theme.textSecondary
                    EditorLabel {   // only on an empty edge: a bar that is on already shows what is there
                        anchors.centerIn: parent
                        visible: edge.off && !cell.isHot
                        rotation: edge.modelData === "left" ? -90 : edge.modelData === "right" ? 90 : 0
                        text: zones.ov.editor.barName(edge.modelData) + " · " + zones.ov.editor.placeName(cell.section)
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                    }
                }
            }
        }
    }

    Repeater {   // 4 corner zones with the live morphed corner shape
        model: Catalog.cornerIds
        Item {
            id: cornerZone
            required property string modelData
            readonly property bool isR: modelData === "tr" || modelData === "br"
            readonly property bool isB: modelData === "bl" || modelData === "br"
            readonly property bool isHot: zones.hot !== null && zones.hot.kind === "corner" && zones.hot.id === modelData
            readonly property var curKeys: (ShellState.layout.corners || {})[modelData] || []
            readonly property var spec: CornerGeometry.cornerMorphSpec(modelData, curKeys.length + (isHot ? 1 : 0), {
                radius: Number(ShellState.barValue("top", "cornerRadius")) || 0,
                chamfer: Number(ShellState.barValue("top", "chamferSize")) || 0,
                chamferAngle: Number(ShellState.barValue("top", "chamferAngle")) || 45,
                flush: ShellState.bar("top").attach === "flush",
                cornerStyle: (ShellState.layout.cornerStyles || {})[modelData] || null
            })
            x: isR ? zones.width - width - 6 : 6
            y: isB ? zones.height - height - 6 : 6
            width: isHot ? 88 : 80
            height: isHot ? 62 : 56
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: cornerZone.isHot ? zones.hotFill : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.25)
                    strokeColor: cornerZone.isHot ? Theme.signal : Theme.textSecondary
                    strokeWidth: cornerZone.isHot ? 2 : 1
                    PathSvg { path: CornerGeometry.cornerPath(cornerZone.width, cornerZone.height, Object.assign({ inset: 1, armX: 38, armY: 32 }, cornerZone.spec)) }
                }
            }
        }
    }

    Rectangle {   // the notch bay under the pointer
        readonly property var r: zones.hot !== null && zones.hot.kind === "notch" ? zones.hot.previewRect : null
        visible: r !== null
        x: r ? r.x : 0; y: r ? r.y : 0; width: r ? r.w : 0; height: r ? r.h : 0
        radius: Theme.corner(6)
        color: zones.hotFill
        border.width: 2; border.color: Theme.signal
    }

    Rectangle {   // the module in the air, just off the pointer so the target stays visible
        id: ghost
        readonly property var d: Ui.drag
        readonly property bool below: d !== null && d.y < zones.height / 2
        x: d ? Math.max(8, Math.min(zones.width - width - 8, d.x - width / 2)) : 0
        y: d ? Math.max(8, Math.min(zones.height - height - 8, below ? d.y + 26 : d.y - height - 18)) : 0
        width: ghostRow.implicitWidth + 24; height: 30; radius: Theme.corner(7)
        color: Theme.surface
        border.width: 1; border.color: zones.hot || zones.toBin ? Theme.signal : Theme.textSecondary
        Row {
            id: ghostRow
            anchors.centerIn: parent
            spacing: 8
            EditorLabel { text: ghost.d ? zones.ov.editor.labelOf(ghost.d.key) : ""; color: Theme.text; font.pixelSize: Theme.sizeSm }
            EditorLabel {
                objectName: "dropNote"
                text: zones.toBin ? "→ " + qsTr("REMOVE") : zones.hot ? "→ " + [zones.hot.label, zones.orderNote(zones.hot)].filter(s => s).join(" · ") + zones.ov.offNote : qsTr("take it to an edge")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeSm; font.weight: Font.Medium
            }
        }
    }
}
