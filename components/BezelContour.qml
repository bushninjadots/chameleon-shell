import QtQuick
import qs.services
import "Geometry.js" as G

QtObject {
    required property real width
    required property real height
    required property string outputName
    readonly property real x0: ShellState.bezelLeft
    readonly property real y0: ShellState.bezelRimTop
    readonly property real x1: Math.max(x0 + 20, width - ShellState.bezelRight)
    readonly property real y1: Math.max(y0 + 20, height - ShellState.bezelRimBottom)
    readonly property real barX: ShellState.bezelBarX
    readonly property var cfg: ShellState.bezelCfg
    readonly property var corner: G.bezelCorner({
        innerRadius: ShellState.bezelInnerRadius ?? cfg.innerRadius ?? (ShellState.barValue("top", "cornerRadius") || 6),
        innerChamfer: ShellState.bezelInnerChamfer ?? cfg.innerChamfer ?? (ShellState.barValue("top", "chamferSize") || 0)
    }, x1 - x0, y1 - y0)
    readonly property var topTabs: Ui.frameTabs[outputName + ":top"] || []
    readonly property var bottomTabs: Ui.frameTabs[outputName + ":bottom"] || []
    readonly property var topBays: Ui.frameNotches[outputName + ":top"] || []
    readonly property var bottomBays: Ui.frameNotches[outputName + ":bottom"] || []
    readonly property var leftBays: Ui.frameNotches[outputName + ":left"] || []
    readonly property var rightBays: Ui.frameNotches[outputName + ":right"] || []

    function cut(grow) { return G.cutoutPath(x0, y0, x1, y1, options(grow)) }
    // the bays that outline draws (FrameMusicLayer hugs them)
    function bays() { return G.cutoutBays(x0, y0, x1, y1, options(0)) }
    function options(grow) {
        return {
            radius: corner.radius, chamfer: corner.chamfer, grow: grow,
            shoulder: corner.style === "round" ? Math.min(corner.radius * 0.25, 4) : 0,
            barX: barX, barW: width - barX * 2,
            railY: y0, railH: Math.max(0, y1 - y0),
            topNotches: topBays.length ? topBays : ShellState.bezelTopNotches,
            bottomNotches: bottomBays.length ? bottomBays : ShellState.bezelBottomNotches,
            leftNotches: leftBays,
            rightNotches: rightBays,
            topTabs: topTabs, bottomTabs: bottomTabs
        }
    }
}
