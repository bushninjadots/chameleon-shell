import QtQuick
import qs.services
import "Plates.js" as Plates

// PanelPlate — the look's button style (geometry "buttonStyle", Plates.js) behind a button inside an open island, so the
// island's buttons match the bar's. Without a style (`styled` false) it draws nothing and the button keeps its own box.
WellShape {
    id: root
    property bool hovered: false
    property bool marked: false               // chosen, on or focused: drawn with a line in `mark`
    property color mark: Theme.signal
    anchors.fill: parent
    z: -1
    zone: "global"                            // a panel can hang from any edge: the whole wallpaper, not the strip under the top bar
    visible: styled
    kind: String(ShellState.barValue("top", "buttonStyle") || "")
    readonly property real endRadius: ball ? height / 2 : 0      // how round its ends are, for what is drawn over it
    standing: kind === "segments" ? false : height > 34         // a slant on a tall tile would eat its text
    line: mark
    lineWidth: marked ? 1.25 : 0
    heat: hovered ? 0.6 : 0
    Behavior on heat { NumberAnimation { duration: Theme.animMs(120) } }
}
