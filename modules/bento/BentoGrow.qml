import QtQuick
import qs.services
import "../island/BarPopoutMath.js" as M

// BentoGrow — the box the Control Center is drawn at while it opens and closes: the module islands' motion (PopoutGrow)
// in the popup window's coordinates. top = the bar's edge; opensUp mirrors the outline, so only the page box flips.
QtObject {
    id: grow
    required property var pop
    required property Item slab
    readonly property bool growing: pop.morph && Theme.motionStyle === "slide" && !Theme.reducedMotion
    readonly property bool moving: growing && pop.openT < 1
    readonly property var span: M.grownSpan(moving ? pop.notchJoin || pop.wingJoin : null, pop.dx1, pop.dx1 + pop.panelW, pop.st.s, M.growth(pop.openT))
    readonly property real x: pop.morph ? span.x0 - pop.x0 : 0
    readonly property real width: pop.morph ? span.x1 - span.x0 : pop.boxW
    readonly property real over: growing && pop.openT > 1 ? Math.min(12, (pop.openT - 1) * slab.height * 0.4) : 0      // as PopoutGrow
    readonly property real height: moving ? Math.round(slab.height * Math.max(0, pop.openT)) : Math.round(slab.height + over)
    readonly property real y: pop.opensUp ? slab.y + slab.height - height : slab.y
    readonly property real slide: (pop.opensUp ? 1 : -1) * (slab.height - height)
    readonly property real s: Math.min(pop.st.s, height / 2)         // shoulders and corners shrink into a panel this short
    readonly property real br: Math.min(pop.st.br, height / 2)
}
