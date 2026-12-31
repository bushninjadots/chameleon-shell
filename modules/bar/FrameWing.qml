import QtQuick
import qs.services
import "BarGeometry.js" as BarGeometry

// FrameWing — tells the screen frame where a prism wing is, so that the frame's own edge bends round it (Ui.frameTabs, as
// FrameTabReporter does for islands). It follows the wing's width while its faces roll.
Item {
    id: root
    required property var prism
    readonly property var bar: prism.barWin
    readonly property bool on: prism.framed && prism.visible && prism.width > 0 && bar.isBottom !== true
    // along the bar's window, which is as wide as the screen; read from what moves, so it follows
    readonly property real at: {
        let x = 0
        for (let p = prism; p && p !== root.bar.contentItem; p = p.parent) x += p.x
        return x
    }
    readonly property var bay: on ? BarGeometry.wingBay(prism.wing, prism.wing === "left" ? 0 : Math.round(at),
        prism.wing === "right" ? root.bar.width : Math.round(at + prism.width), prism.height, ShellState.wingDepth(root.bar.barId), prism.slant) : null
    onBayChanged: Ui.setFrameTab(bar.outputName + ":" + bar.barId, "wing:" + (prism.wing || "center"), bay)
    Component.onDestruction: Ui.setFrameTab(bar.outputName + ":" + bar.barId, "wing:" + (prism.wing || "center"), null)
    Accessible.ignored: true
}
