pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DrumShade — the soft shade along the two long edges of a prism, so a turning face seems to tuck inside. It has the
// island's own corners: square, it would show as a dark square around every rounded or cut one. Where a panel hangs from
// the island (box.cut) it is left out with the island's fill, or it would draw a dark line across the panel's mouth.
Item {
    id: shade
    required property AdaptiveContainer box
    readonly property color dark: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.36)
    readonly property color clear: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0)
    readonly property real depth: Math.min(0.5, 5 / Math.max(1, height))
    anchors.fill: parent
    Accessible.ignored: true
    Repeater {
        model: shade.box.fillRegions.length
        Item {
            id: part
            required property int index
            readonly property var region: shade.box.fillRegions[index] || shade.box.noRegion
            x: region.x; y: region.y; width: region.w; height: region.h; clip: shade.box.cut !== null
            Rectangle {
                x: -part.x; y: -part.y; width: shade.width; height: shade.height
                // a round corner that touches the middle of a cut one is 1.71 times as large as the cut
                radius: Math.min(height / 2, shade.box.effRadius > 0 ? shade.box.effRadius : shade.box.effChamfer * 1.71)
                color: "transparent"
                gradient: Gradient {
                    GradientStop { position: 0; color: shade.dark }
                    GradientStop { position: shade.depth; color: shade.clear }
                    GradientStop { position: 1 - shade.depth; color: shade.clear }
                    GradientStop { position: 1; color: shade.dark }
                }
            }
        }
    }
}
