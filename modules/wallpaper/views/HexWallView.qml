pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "WallViewSchema.js" as WVS

// HexWallView — virtualized 2D honeycomb ("hex") and cylindrical wall ("wall") views.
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
    readonly property bool moving: false
    readonly property int cols: Math.max(2, Math.round((viewCfg && viewCfg.cols) || (mode === "hex" ? 7 : 5)))
    readonly property int rows: Math.max(1, Math.round((viewCfg && viewCfg.rows) || 3))
    property int rowOffset: 0
    property real wheelAccum: 0

    function syncRowWindow() {
        if (count <= 0 || curIdx < 0) { rowOffset = 0; return }
        const maxOff = Math.max(0, Math.ceil(count / cols) - rows)
        const curRow = Math.floor(curIdx / cols)
        let next = rowOffset
        if (curRow < next) next = curRow
        else if (curRow >= next + rows) next = curRow - rows + 1
        rowOffset = Math.max(0, Math.min(maxOff, next))
    }

    onCurIdxChanged: syncRowWindow()
    onColsChanged: syncRowWindow()
    onRowsChanged: syncRowWindow()
    onCountChanged: syncRowWindow()
    Component.onCompleted: syncRowWindow()

    function step(dx, dy) {
        if (count <= 0) return
        const d = (dx || 0) + (dy || 0) * cols
        if (!d) return
        const next = Math.max(0, Math.min(count - 1, curIdx + d))
        if (next !== curIdx) selected(next, d > 0 ? 1 : -1)
    }

    HoverHandler {
        id: lensHover
        enabled: root.visible && root.mode === "hex"
        blocking: false
    }

    WheelHandler {
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            const d = e.pixelDelta.y ? -e.pixelDelta.y : e.pixelDelta.x ? -e.pixelDelta.x : -(e.angleDelta.y || e.angleDelta.x)
            root.wheelAccum += d
            if (Math.abs(root.wheelAccum) >= 52) {
                const dir = root.wheelAccum > 0 ? 1 : -1
                root.wheelAccum = 0
                const maxOff = Math.max(0, Math.ceil(root.count / root.cols) - root.rows)
                const nextOff = Math.max(0, Math.min(maxOff, root.rowOffset + dir))
                if (nextOff !== root.rowOffset) {
                    root.rowOffset = nextOff
                    const targetIdx = Math.max(0, Math.min(root.count - 1, root.curIdx + dir * root.cols))
                    if (targetIdx !== root.curIdx) root.selected(targetIdx, dir)
                } else {
                    root.step(dir, 0)
                }
            }
        }
    }

    readonly property var slots: root.mode === "hex"
        ? WVS.hexLayout(root.count, root.curIdx, root.rowOffset, root.width, root.height, root.viewCfg || WVS.DEFAULTS.hex, lensHover.point.position.x, lensHover.point.position.y, lensHover.hovered)
        : WVS.wallLayout(root.count, root.curIdx, root.rowOffset, root.width, root.height, root.viewCfg || WVS.DEFAULTS.wall)

    Repeater {
        model: root.slots

        Item {
            id: cellHost
            required property var modelData
            readonly property var entry: root.modelList[modelData.dataIdx] || null
            readonly property bool isStar: Boolean(entry && !entry.isRemote && root.stars.indexOf(entry.path) >= 0)
            x: modelData.x
            y: modelData.y
            width: modelData.w
            height: modelData.h
            z: modelData.z
            opacity: modelData.opacity

            Behavior on x { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }
            Behavior on y { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }

            transform: [
                Rotation {
                    origin.x: cellHost.width / 2
                    origin.y: cellHost.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: cellHost.modelData.rotY || 0
                },
                Rotation {
                    origin.x: cellHost.width / 2
                    origin.y: cellHost.height / 2
                    axis { x: 0; y: 0; z: 1 }
                    angle: cellHost.modelData.rotZ || 0
                },
                Scale {
                    origin.x: cellHost.width / 2
                    origin.y: cellHost.height / 2
                    xScale: cellHost.modelData.scale || 1
                    yScale: xScale
                    Behavior on xScale { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }
                }
            ]

            WallCard {
                anchors.fill: parent
                itemData: cellHost.entry
                selected: cellHost.modelData.selected
                starred: cellHost.isStar
                shapeKind: root.mode === "hex" ? 2 : 0
                cornerRadius: cellHost.modelData.radius || 8
                dimFactor: cellHost.modelData.dim || 0
                applyPulse: root.applyPulse
                sourceSizeW: 300
                sourceSizeH: 220
                onClicked: {
                    const idx = cellHost.modelData.dataIdx
                    if (idx === root.curIdx) root.applied(idx)
                    else root.selected(idx, idx >= root.curIdx ? 1 : -1)
                }
                onDoubleClicked: root.applied(cellHost.modelData.dataIdx)
            }
        }
    }
}
