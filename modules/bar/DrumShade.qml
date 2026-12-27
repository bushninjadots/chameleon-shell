import QtQuick
import qs.services
import qs.components

// DrumShade — the soft shade along the two long edges of a prism, so a turning face seems to tuck inside. It has the
// island's own corners: square, it would show as a dark square around every rounded or cut one.
Rectangle {
    id: shade
    required property AdaptiveContainer box
    readonly property color dark: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.36)
    readonly property color clear: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0)
    readonly property real depth: Math.min(0.5, 5 / Math.max(1, height))
    anchors.fill: parent
    // a round corner that touches the middle of a cut one is 1.71 times as large as the cut
    radius: Math.min(height / 2, box.effRadius > 0 ? box.effRadius : box.effChamfer * 1.71)
    color: "transparent"
    Accessible.ignored: true
    gradient: Gradient {
        GradientStop { position: 0; color: shade.dark }
        GradientStop { position: shade.depth; color: shade.clear }
        GradientStop { position: 1 - shade.depth; color: shade.clear }
        GradientStop { position: 1; color: shade.dark }
    }
}
