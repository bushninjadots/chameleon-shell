pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "WallViewSchema.js" as WVS

// SlicesDepthView — continuous coverflow ("depth") and diagonal blade ribbon ("slices").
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

    property real animPos: Math.max(0, curIdx)
    property real wheelAccum: 0
    readonly property bool moving: glide.running
    readonly property int count: modelList ? modelList.length : 0

    function step(dx, dy) {
        if (count < 2) return
        const delta = (dx || dy || 0)
        if (!delta) return
        const next = WVS.wrapIndex(curIdx + delta, count)
        selected(next, delta > 0 ? 1 : -1)
    }

    function snapTo(idx) {
        glide.stop()
        animPos = Math.max(0, idx)
    }

    onCurIdxChanged: {
        if (count <= 0) { snapTo(0); return }
        if (Theme.reducedMotion || count === 1) { snapTo(curIdx); return }
        const curW = WVS.wrapIndex(Math.round(animPos), count)
        let d = curIdx - curW
        if (d > count / 2) d -= count
        else if (d < -count / 2) d += count
        if (Math.abs(d) > 12) { snapTo(curIdx); return }
        glide.to = animPos + d
        glide.restart()
    }
    onModelListChanged: snapTo(Math.max(0, curIdx))

    NumberAnimation {
        id: glide
        target: root
        property: "animPos"
        duration: Theme.animMs(260)
        easing.type: Easing.OutCubic
    }

    readonly property var slots: root.mode === "slices"
        ? WVS.slicesLayout(root.count, root.animPos, root.width, root.height, root.viewCfg || WVS.DEFAULTS.slices)
        : WVS.depthLayout(root.count, root.animPos, root.width, root.height, root.viewCfg || WVS.DEFAULTS.depth)

    WheelHandler {
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            const d = e.pixelDelta.x ? -e.pixelDelta.x : e.pixelDelta.y ? -e.pixelDelta.y : -(e.angleDelta.y || e.angleDelta.x)
            root.wheelAccum += d
            if (Math.abs(root.wheelAccum) >= 48) {
                const s = root.wheelAccum > 0 ? 1 : -1
                root.wheelAccum = 0
                root.step(s, 0)
            }
        }
    }

    Repeater {
        model: root.slots

        Item {
            id: cardHost
            required property var modelData
            readonly property var entry: root.modelList[modelData.dataIdx] || null
            readonly property bool isStar: Boolean(entry && !entry.isRemote && root.stars.indexOf(entry.path) >= 0)
            x: modelData.x
            y: modelData.y
            width: modelData.w
            height: modelData.h
            z: modelData.z
            opacity: modelData.opacity

            transform: [
                Rotation {
                    origin.x: cardHost.width / 2
                    origin.y: cardHost.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: cardHost.modelData.rotY || 0
                },
                Scale {
                    origin.x: cardHost.width / 2
                    origin.y: cardHost.height / 2
                    xScale: cardHost.modelData.scale || 1
                    yScale: xScale
                }
            ]

            WallCard {
                anchors.fill: parent
                itemData: cardHost.entry
                selected: cardHost.modelData.selected
                starred: cardHost.isStar
                shapeKind: root.mode === "slices" ? 3 : (cardHost.modelData.chamfer ? 1 : 0)
                cornerRadius: cardHost.modelData.radius || 8
                skewPx: cardHost.modelData.skewPx || 0
                dimFactor: cardHost.modelData.dim || 0
                applyPulse: root.applyPulse
                showTitle: root.mode === "depth" && cardHost.modelData.selected
                sourceSizeW: root.mode === "slices" ? 420 : 480
                sourceSizeH: 360
                onClicked: {
                    const idx = cardHost.modelData.dataIdx
                    if (idx === root.curIdx && !root.moving) root.applied(idx)
                    else root.selected(idx, idx >= root.curIdx ? 1 : -1)
                }
                onDoubleClicked: root.applied(cardHost.modelData.dataIdx)
            }
        }
    }
}
