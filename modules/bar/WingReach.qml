import QtQuick
import qs.services
import "../island/BarPopoutMath.js" as PM

// WingReach — how much wider a prism wing is while a panel hangs from it (Control Center, a module's island), so that wing
// and panel are one piece: the wing's slants run into the panel's sides. NotchMotionHost does the same for notches.
QtObject {
    id: root
    required property var prism
    readonly property string wing: prism.wing || "center"
    readonly property real extra: {
        const b = prism.barWin
        if (!(prism.slant > 0) || !b || !b.wingBoxes) return 0
        const st = b.popouts, pn = b.bentoPanel
        const by = (j, p) => j && j.wing === root.wing && p > 0.001 ? (j.want - prism.restW) * PM.growth(p, Theme.motionStyle) : 0
        const way = st && st.travelling && st.wingJoin ? PM.wingJoinFor(b, root.wing, st.panelItem.x, st.panelItem.x + st.panelW, true) : null
        return Math.round(Math.max(0, by(st && (way || st.wingJoin), st ? st.reveal : 0), by(pn && (b.bentoView !== "" || pn.closing) && pn.wingJoin, pn ? pn.openT : 0)))
    }
}
