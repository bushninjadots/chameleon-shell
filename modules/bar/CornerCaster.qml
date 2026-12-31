import QtQuick
import qs.components

// CornerCaster — what casts the shadow of a corner piece (CornerDock): a box with its free corner as round or cut as the piece, or
// the two arms of a bracket. It goes on past the corner of the screen, so only that one corner shows.
Item {
    id: root
    required property var pod
    anchors.fill: parent
    readonly property var plan: pod.plan
    readonly property var grown: plan.grown ? plan.box : null      // opening into its panel: one box
    readonly property bool tile: pod.kind === "island"
    readonly property bool arms: pod.kind === "bracket" && !grown && pod.cells.length > 0
    readonly property real past: tile ? 0 : 60 + Math.max(pod.podW, pod.podH)
    Repeater {
        model: !root.pod.shown || root.pod.fillMode === "none" || root.pod.bezelFusedCorner ? 0 : root.arms ? 3 : 1
        Item {
            required property int index
            readonly property real w: root.grown ? root.grown.w : root.tile ? root.pod.podW - (root.plan.m || 0) : root.plan.R || root.plan.D || (index === 0 ? root.pod.podW - 27 : index === 1 ? root.plan.T : root.plan.H - 14) || 0
            readonly property real h: root.grown ? root.grown.h : root.tile ? root.pod.podH - (root.plan.m || 0) : root.plan.R || root.plan.D || (index === 1 ? root.pod.podH - 27 : index === 0 ? root.plan.T : root.plan.H - 14) || 0
            readonly property real off: root.tile ? root.plan.m || 0 : -root.past
            x: root.pod.isRight ? root.pod.podW - off - width : off; width: root.tile ? w : w + root.past
            readonly property bool cutaway: root.plan.D > 0
            y: root.pod.isBottom ? root.pod.podH - (cutaway ? 0 : off) - height : cutaway ? 0 : off; height: root.tile || cutaway ? h : h + root.past
            ShadowCaster {
                radius: root.grown ? root.grown.r || 0 : root.plan.D ? 0 : root.plan.R || 17; chamfer: root.grown ? root.grown.cut || 0 : 0
                readonly property real lean: root.plan.D ? (root.pod.isBottom ? -root.plan.D : root.plan.D) : 0      // the cut plate's one slanted side
                slantLeft: root.pod.isRight ? lean : 0; slantRight: root.pod.isRight ? 0 : lean
            }
        }
    }
}
