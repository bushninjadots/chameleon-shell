import QtQuick
import qs.services
import "BarPopoutMath.js" as M

// PopoutGrow — the box a popout is drawn at while it opens and closes. With the slide style the panel grows out of the
// bar: its outline starts at the bar's edge (as wide as the notch it hangs from, M.grownSpan) and follows the reveal,
// so its shoulders and the bar's line stay joined at every step; the page slides in behind it. Other styles scale or
// fade the finished panel, so there the box is the panel itself.
Item {
    id: grow
    required property var stage
    required property Item panel
    readonly property bool growing: stage.slideReveal && !stage.detached && !Theme.reducedMotion
    readonly property bool moving: growing && stage.reveal < 1
    readonly property var span: M.grownSpan(moving ? stage.notchJoin || stage.wingJoin : null, panel.x, panel.x + panel.width, stage.cutJoin ? 0 : stage.flare, M.growth(stage.reveal))
    // content that arrives or folds while the panel is open (a network list, a tab) moves the far edge there; the page
    // itself is laid out once, and the box uncovers it
    property real restH: panel.height
    Behavior on restH {
        enabled: grow.stage.reveal > 0.02 && !grow.stage.detached && !Theme.reducedMotion
        NumberAnimation { duration: Theme.animMs(170); easing.type: Easing.OutCubic }
    }
    readonly property bool clipping: moving || Math.abs(restH - panel.height) > 0.5
    readonly property real hidden: stage.isBottom ? panel.height - height : height - restH      // how far the page is pushed back
    readonly property real corner: Math.min(stage.corner, height / 2)
    readonly property var flares: !moving ? stage.flares : stage.sideFlares(x, width, M.flareRadius(stage.flare, y, height, corner, stage.edgeLine, stage.isBottom))
    // the line runs inside the box's edge, so its sides are as sharp as the bar's own (on the edge they blur over two pixels)
    readonly property real half: stage.strokeHalf
    readonly property var svg: M.panelSvg(x + half, stage.isBottom || stage.detached ? y + half : y, width - 2 * half, height - half * (stage.detached ? 2 : 1), stage.edgeLine, stage.effOverlap,
        flares.left > 0 ? flares.left + half : 0, flares.right > 0 ? flares.right + half : 0, corner, stage.isBottom, flares, stage.chamfered)
    x: span.x0; width: span.x1 - span.x0
    // a lively spring passes its mark: the panel drops a little further with it and comes back (its page goes along)
    readonly property real over: growing && stage.revealRaw > 1 ? Math.min(12, (stage.revealRaw - 1) * restH * 0.4) : 0
    height: Math.round(restH * (moving ? stage.reveal : 1) + over)
    y: stage.isBottom ? panel.y + panel.height - height : panel.y
}
