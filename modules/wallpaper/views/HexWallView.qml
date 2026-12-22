pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "WallViewSchema.js" as WVS
import "WallViewLayout.js" as WVL

// HexWallView — fixed recycled pool + fractional ScrollSpring for Geometric (hex/diamond/rhombus/triangle) & Wall (6 layouts).
Item {
    id: root
    required property var modelList
    required property int curIdx
    required property var stars
    required property real applyPulse
    property string mode: "hex"
    property var viewCfg: ({})

    signal selected(int index, int dir)
    signal applied(int index)

    readonly property int count: modelList ? modelList.length : 0
    readonly property bool moving: rowSpring.moving
    readonly property int cols: Math.max(2, Math.round((viewCfg && viewCfg.cols) || (mode === "hex" ? 7 : 5)))
    readonly property int rows: Math.max(1, Math.round((viewCfg && viewCfg.rows) || 3))
    readonly property bool editorialWall: mode === "wall" && Boolean(viewCfg && viewCfg.gridLayout === "editorial")
    readonly property int edPerBand: 1 + Math.max(1, cols - 2) * 2
    // Cards actually in the layout window (rows+2 or 3 editorial bands), instead of always 88 delegates.
    readonly property int poolSize: Math.max(4, editorialWall ? 3 * edPerBand : cols * (rows + 2))
    readonly property real maxRow: editorialWall ? Math.max(0, (Math.ceil(count / edPerBand) - 1) * 2) : Math.max(0, Math.ceil(count / cols) - rows)
    property real _dragLastY: 0
    property double _dragLastMs: 0

    function rowOf(idx) {
        return editorialWall ? Math.floor(idx / edPerBand) * 2 : Math.floor(idx / cols)
    }

    function syncRowWindow(instant) {
        if (count <= 0 || curIdx < 0) { rowSpring.snap(0); return }
        const curRow = rowOf(curIdx)
        let next = rowSpring.target
        if (editorialWall) next = curRow
        else if (curRow < Math.floor(next + 0.01)) next = curRow
        else if (curRow >= Math.floor(next) + rows) next = curRow - rows + 1
        next = Math.max(0, Math.min(maxRow, next))
        if (Math.abs(next - rowSpring.target) > 0.01) rowSpring.aim(next, Boolean(instant))
    }

    onCurIdxChanged: {
        const curRow = rowOf(Math.max(0, curIdx))
        syncRowWindow(Math.abs(curRow - rowSpring.pos) > rows + 2)
    }
    onColsChanged: syncRowWindow(true)
    onRowsChanged: syncRowWindow(true)
    onEditorialWallChanged: syncRowWindow(true)
    onCountChanged: syncRowWindow(true)
    Component.onCompleted: syncRowWindow(true)

    function step(dx, dy) {
        if (count <= 0) return
        const rowJump = editorialWall ? edPerBand : cols
        const d = (dx || 0) + (dy || 0) * rowJump
        if (!d) return
        const next = Math.max(0, Math.min(count - 1, curIdx + d))
        if (next !== curIdx) selected(next, d > 0 ? 1 : -1)
    }

    ScrollSpring {
        id: rowSpring
        clamped: true
        snapToInt: false
        minPos: 0
        maxPos: root.maxRow
    }

    HoverHandler {
        id: lensHover
        enabled: root.visible && root.mode === "hex"
        blocking: false
    }

    WheelHandler {
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => rowSpring.wheel(e.pixelDelta.y || e.pixelDelta.x, e.angleDelta.y || e.angleDelta.x, 0.75)
    }

    DragHandler {
        target: null
        xAxis.enabled: false
        dragThreshold: 8
        onActiveChanged: {
            if (active) { root._dragLastY = activeTranslation.y; root._dragLastMs = Date.now(); rowSpring.dragStart() }
            else rowSpring.dragEnd()
        }
        onActiveTranslationChanged: {
            if (!active) return
            const now = Date.now(), dt = (now - root._dragLastMs) / 1000.0
            const dy = activeTranslation.y - root._dragLastY
            root._dragLastY = activeTranslation.y; root._dragLastMs = now
            const rowPx = Math.max(90, (root.height - 20) / Math.max(1, root.rows))
            rowSpring.dragDelta(-dy / rowPx, dt)
        }
    }

    readonly property var rawSlots: root.mode === "hex"
        ? WVL.hexLayout(root.count, root.curIdx, rowSpring.pos, root.width, root.height, root.viewCfg || WVS.DEFAULTS.hex, lensHover.point.position.x, lensHover.point.position.y, lensHover.hovered)
        : WVL.wallLayout(root.count, root.curIdx, rowSpring.pos, root.width, root.height, root.viewCfg || WVS.DEFAULTS.wall)
    readonly property var poolSlots: WVL.toPoolSlots(rawSlots, root.poolSize)

    Repeater {
        model: root.poolSize

        Item {
            id: cellHost
            required property int index
            readonly property var slotData: root.poolSlots[index] || null
            readonly property var entry: slotData && root.modelList ? (root.modelList[slotData.dataIdx] || null) : null
            readonly property bool isStar: Boolean(entry && !entry.isRemote && root.stars.indexOf(entry.path) >= 0)
            visible: slotData !== null
            x: slotData ? slotData.x : 0
            y: slotData ? slotData.y : 0
            width: slotData ? slotData.w : 10
            height: slotData ? slotData.h : 10
            z: slotData ? slotData.z : 0
            opacity: slotData ? slotData.opacity : 0

            transform: [
                Rotation {
                    origin.x: cellHost.width / 2
                    origin.y: cellHost.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: cellHost.slotData ? (cellHost.slotData.rotY || 0) : 0
                },
                Rotation {
                    origin.x: cellHost.width / 2
                    origin.y: cellHost.height / 2
                    axis { x: 0; y: 0; z: 1 }
                    angle: cellHost.slotData ? (cellHost.slotData.rotZ || 0) : 0
                },
                Scale {
                    origin.x: cellHost.width / 2
                    origin.y: cellHost.height / 2
                    xScale: cellHost.slotData ? (cellHost.slotData.scale || 1) : 1
                    yScale: xScale
                    Behavior on xScale { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
                }
            ]

            WallCard {
                anchors.fill: parent
                itemData: cellHost.entry
                selected: Boolean(cellHost.slotData && cellHost.slotData.selected)
                starred: cardStar
                readonly property bool cardStar: cellHost.isStar
                shapeKind: cellHost.slotData ? cellHost.slotData.shapeKind : 0
                cornerRadius: cellHost.slotData ? (cellHost.slotData.radius || Theme.corner(8)) : Theme.corner(8)
                dimFactor: cellHost.slotData ? (cellHost.slotData.dim || 0) : 0
                applyPulse: root.applyPulse
                sourceSizeW: 320
                sourceSizeH: 220
                onClicked: {
                    if (!cellHost.slotData) return
                    const idx = cellHost.slotData.dataIdx
                    if (idx === root.curIdx) root.applied(idx)
                    else root.selected(idx, idx >= root.curIdx ? 1 : -1)
                }
                onDoubleClicked: if (cellHost.slotData) root.applied(cellHost.slotData.dataIdx)
            }
        }
    }
}
