import QtQuick
import qs.services
import "Geometry.js" as G
import "StepShape.js" as S

QtObject {
    required property real width
    required property real height
    required property string outputName
    property bool bare: false                      // no frame and no bars, only the widgets, out of the screen's own edge (FrameOver)
    readonly property real x0: bare ? 0 : ShellState.bezelLeft
    readonly property real y0: bare ? 0 : ShellState.bezelRimTop
    readonly property real x1: Math.max(x0 + 20, width - (bare ? 0 : ShellState.bezelRight))
    readonly property real y1: Math.max(y0 + 20, height - (bare ? 0 : ShellState.bezelRimBottom))
    readonly property real barX: ShellState.bezelBarX
    readonly property var cfg: ShellState.bezelCfg
    readonly property var corner: G.bezelCorner(bare ? { innerRadius: 0, innerChamfer: 0 } : {
        innerRadius: ShellState.bezelInnerRadius ?? cfg.innerRadius ?? (ShellState.barValue("top", "cornerRadius") || 6),
        innerChamfer: ShellState.bezelInnerChamfer ?? cfg.innerChamfer ?? (ShellState.barValue("top", "chamferSize") || 0)
    }, x1 - x0, y1 - y0)
    readonly property var topTabs: bare ? [] : Ui.frameTabs[outputName + ":top"] || []
    readonly property var bottomTabs: bare ? [] : Ui.frameTabs[outputName + ":bottom"] || []
    readonly property var topBays: bare ? [] : Ui.frameNotches[outputName + ":top"] || []
    readonly property var bottomBays: bare ? [] : Ui.frameNotches[outputName + ":bottom"] || []
    readonly property var leftBays: bare ? [] : Ui.frameNotches[outputName + ":left"] || []
    readonly property var rightBays: bare ? [] : Ui.frameNotches[outputName + ":right"] || []

    // the desktop widgets that hang from the frame here (modules/widgets/frame/FramePanels.qml)
    readonly property var panels: Ui.framePanels[outputName + (bare ? ":over" : "")] || null

    // the steps of the bars that are part of the frame (modules/bar/FrameStep.qml), in screen px along each edge
    readonly property var steps: {
        const m = {}
        if (bare) return null
        for (const e of ["top", "right", "bottom", "left"]) if (Ui.frameSteps[outputName + ":" + e]) m[e] = Ui.frameSteps[outputName + ":" + e]
        return Object.keys(m).length ? S.sides(m) : null
    }

    function cut(grow) { return G.cutoutPath(x0, y0, x1, y1, options(grow)) }
    // the bays that outline draws (FrameMusicLayer hugs them)
    function bays() { return G.cutoutBays(x0, y0, x1, y1, options(0)) }
    // what the bars take of the frame's edges, without the widgets
    function barBays() { return G.cutoutBays(x0, y0, x1, y1, options()) }
    function options(grow) {
        return {
            radius: corner.radius, chamfer: corner.chamfer, grow: grow || 0,
            shoulder: corner.style === "round" ? Math.min(corner.radius * 0.25, 4) : 0,
            barX: barX, barW: width - barX * 2,
            railY: y0, railH: Math.max(0, y1 - y0),
            topNotches: topBays.length ? topBays : bare ? [] : ShellState.bezelTopNotches,
            bottomNotches: bottomBays.length ? bottomBays : bare ? [] : ShellState.bezelBottomNotches,
            leftNotches: leftBays,
            rightNotches: rightBays,
            steps: steps, topTabs: topTabs, bottomTabs: bottomTabs, panels: grow === undefined ? null : panels
        }
    }
}
