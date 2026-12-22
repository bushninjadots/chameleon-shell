pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "WallViewSchema.js" as WVS
import "WallViewLayout.js" as WVL

// SlicesDepthView — zero-allocation recycled card pool + continuous ScrollSpring wheel/drag physics.
Item {
    id: root
    required property var modelList
    required property int curIdx
    required property var stars
    required property real applyPulse
    property string mode: "depth"
    property var viewCfg: ({})

    signal selected(int index, int dir)
    signal applied(int index)

    readonly property int count: modelList ? modelList.length : 0
    readonly property int poolSize: 17
    readonly property bool moving: spring.moving
    property bool _syncingIdx: false
    property real _dragLastX: 0
    property double _dragLastMs: 0

    function step(dx, dy) {
        if (count < 2) return
        const delta = (dx || dy || 0)
        if (!delta) return
        spring.aim(Math.round(spring.target) + delta, false)
    }

    onCurIdxChanged: {
        if (_syncingIdx || count <= 0) return
        if (count === 1) { spring.snap(0); return }
        const tWrapped = WVS.wrapIndex(Math.round(spring.target), count)
        if (tWrapped === curIdx) return
        let d = curIdx - tWrapped
        if (d > count / 2) d -= count
        else if (d < -count / 2) d += count
        if (Math.abs(d) > 12 || Theme.reducedMotion) spring.snap(curIdx)
        else spring.aim(spring.target + d, false)
    }

    onModelListChanged: if (count > 0) spring.snap(Math.max(0, curIdx))

    ScrollSpring {
        id: spring
        snapToInt: true
        onPositionChanged: p => {
            if (root.count <= 0) return
            const wi = WVS.wrapIndex(Math.round(p), root.count)
            if (wi >= 0 && wi !== root.curIdx) {
                root._syncingIdx = true
                root.selected(wi, spring.velocity >= 0 ? 1 : -1)
                root._syncingIdx = false
            }
        }
    }

    readonly property var rawSlots: root.mode === "slices"
        ? WVL.slicesLayout(root.count, spring.pos, root.width, root.height, root.viewCfg || WVS.DEFAULTS.slices)
        : WVL.depthLayout(root.count, spring.pos, root.width, root.height, root.viewCfg || WVS.DEFAULTS.depth)
    readonly property var poolSlots: WVL.toPoolSlots(rawSlots, root.poolSize)

    WheelHandler {
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => spring.wheel(e.pixelDelta.x || e.pixelDelta.y, e.angleDelta.y || e.angleDelta.x, 1.0)
    }

    DragHandler {
        id: dragH
        target: null
        yAxis.enabled: false
        dragThreshold: 8
        onActiveChanged: {
            if (active) {
                root._dragLastX = activeTranslation.x
                root._dragLastMs = Date.now()
                spring.dragStart()
            } else {
                spring.dragEnd()
            }
        }
        onActiveTranslationChanged: {
            if (!active) return
            const now = Date.now()
            const dt = (now - root._dragLastMs) / 1000.0
            const dx = activeTranslation.x - root._dragLastX
            root._dragLastX = activeTranslation.x
            root._dragLastMs = now
            const pxPerCard = Math.max(70, Number((root.viewCfg && root.viewCfg.spacing) || 120))
            spring.dragDelta(-dx / pxPerCard, dt)
        }
    }

    Repeater {
        model: root.poolSize

        Item {
            id: cardHost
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
                    origin.x: cardHost.width / 2
                    origin.y: cardHost.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: cardHost.slotData ? (cardHost.slotData.rotY || 0) : 0
                },
                Scale {
                    origin.x: cardHost.width / 2
                    origin.y: cardHost.height / 2
                    xScale: cardHost.slotData ? (cardHost.slotData.scale || 1) : 1
                    yScale: xScale
                }
            ]

            WallCard {
                anchors.fill: parent
                itemData: cardHost.entry
                selected: Boolean(cardHost.slotData && cardHost.slotData.selected)
                starred: cardHost.isStar
                shapeKind: cardHost.slotData ? cardHost.slotData.shapeKind : 0
                cornerRadius: cardHost.slotData ? (cardHost.slotData.radius || Theme.corner(8)) : Theme.corner(8)
                skewPx: cardHost.slotData ? (cardHost.slotData.skewPx || 0) : 0
                dimFactor: cardHost.slotData ? (cardHost.slotData.dim || 0) : 0
                applyPulse: root.applyPulse
                showTitle: root.mode === "depth" && Boolean(cardHost.slotData && cardHost.slotData.selected)
                sourceSizeW: root.mode === "slices" ? 420 : 480
                sourceSizeH: 360
                onClicked: {
                    if (!cardHost.slotData) return
                    const idx = cardHost.slotData.dataIdx
                    if (idx === root.curIdx && !root.moving) root.applied(idx)
                    else {
                        let d = idx - WVS.wrapIndex(Math.round(spring.target), root.count)
                        if (d > root.count / 2) d -= root.count
                        else if (d < -root.count / 2) d += root.count
                        spring.aim(Math.round(spring.target) + d, false)
                    }
                }
                onDoubleClicked: if (cardHost.slotData) root.applied(cardHost.slotData.dataIdx)
            }
        }
    }
}
