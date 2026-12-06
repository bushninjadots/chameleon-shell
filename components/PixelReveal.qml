pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "MotionText.js" as MT

// PixelReveal (inspiration round 2, R4) — a popup materialises as a dot-matrix cover that dissolves row by row from
// the edge it opened from (~300 ms). Place it over the panel (anchors.fill: box) and call play() when the panel
// appears. Cells exist only during the reveal (nothing at rest); skipped with reduced motion. `cut` keeps the
// cover off the panel's rounded / chamfered corners.
Item {
    id: root
    property color color: Theme.base
    property int cell: 16
    property real cut: 0
    property bool fromTop: true
    property var _cells: []

    function play() {
        if (!visible || !Theme.settled || Theme.reducedMotion || width <= 0 || height <= 0) { _cells = []; return }
        const effCell = Math.max(cell, Math.ceil(Math.sqrt((width * height) / 72)))
        const r = MT.revealCells(width, height, effCell, cut, fromTop, Math.random)
        _cells = r.cells
        done.interval = Theme.animMs(r.totalMs) + 20
        done.restart()
    }
    onVisibleChanged: if (!visible) { done.stop(); _cells = [] }
    Timer { id: done; onTriggered: root._cells = [] }
    Connections { target: Theme; function onReducedMotionChanged() { if (Theme.reducedMotion) { done.stop(); root._cells = [] } } }

    Repeater {
        model: root._cells
        Rectangle {
            id: px
            required property var modelData
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            color: root.color
            SequentialAnimation on opacity {
                PauseAnimation { duration: Theme.animMs(px.modelData.delay) }
                NumberAnimation { to: 0; duration: Theme.animMs(90); easing.type: Easing.OutCubic }
            }
        }
    }
}
