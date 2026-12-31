import QtQuick
import qs.components

// BarShadows — the shadows in a bar's window. A bar that is part of the screen frame gets none from its open islands: the
// frame is another window behind this one, so they would fall on it.
PanelShadows {
    required property var barWin
    readonly property bool below: barWin.bezelMerged && barWin.popouts.reveal > 0
    part: "bar"; visible: barWin.popoutStageH > 0
    nearTop: below && !barWin.isBottom ? barWin.popouts.barEdge : 0
    nearBottom: below && barWin.isBottom ? barWin.height - barWin.popouts.barEdge : 0
}
