import QtQuick
import qs.components

// CornerCaster — what casts the shadow of a corner pod (CornerDock): its box, or the two arms of an L. A pod that starts in the
// screen's corner goes on past it, so that only its inner corner is round.
Item {
    id: root
    required property var pod
    anchors.fill: parent
    readonly property real past: pod.topFlush || pod.arcMode ? 130 : 0
    Repeater {
        model: root.pod.keys.length === 0 || root.pod.fillMode === "none" || root.pod.bezelFusedCorner ? 0 : root.pod.lMode ? 2 : 1
        Item {
            required property int index
            readonly property real w: root.pod.lMode && index === 0 ? root.pod.armW : root.pod.podW
            readonly property real h: index === 1 ? root.pod.armH : root.pod.podH
            x: root.pod.isRight ? root.pod.podW - w : -root.past; width: w + root.past
            y: root.pod.isBottom ? root.pod.podH - h : -root.past; height: h + root.past
            ShadowCaster {
                radius: Math.min(root.pod.podH, root.pod.podShape.innerRadius)
                chamfer: root.pod.padCut === 14 ? root.pod.podShape.innerChamfer : 0       // cut corners
            }
        }
    }
}
