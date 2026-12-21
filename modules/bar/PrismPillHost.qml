pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// PrismPillHost — the prism island in the cutout shape's centre bay (chameleon-66b), in place of DynamicPillHost.
// DynamicBar keeps the id prismPill and reads center / on / item / seatW() from here; SectionStrip reads barWin.prismCenter.
Loader {
    id: host
    required property var barWin
    // bars.<id>.prism.enabled turns the top bar's centre into a prism island (islands/frameless: SectionStrip)
    readonly property bool center: !host.barWin.isBottom && Boolean(host.barWin.cfg.prism && host.barWin.cfg.prism.enabled === true)
    // the cutout bay seats it here; pill-only keeps its pill (the prism has no seat there)
    readonly property bool on: host.center && host.barWin.isCutout && !host.barWin.isRuler
    // width the side budgets reserve: the prism's widest face (stable while it rolls), else the pill's width
    function seatW(pill) { return pill ? (pill.layoutW ?? pill.width) : 0 }
    z: 5
    active: host.on
    x: host.item ? Math.round((host.barWin.width - host.item.width) / 2) : 0
    y: Math.round(host.barWin.attach === "flush" ? 0 : (host.barWin.inset + 2))
    sourceComponent: Component { PrismStrip { barWin: host.barWin; faceH: host.barWin.barH - 4 } }
    // cutout bay status hairline: lights gently when the seated prism is pinned or scrolled off its home face
    Rectangle {
        parent: host.barWin.contentItem
        visible: host.on && host.item !== null
        z: 6
        x: host.x + 12
        y: host.y + (host.item ? host.item.height : 0) + 1
        width: host.item ? Math.max(0, host.item.width - 24) : 0
        height: 1.5
        radius: 1
        color: Theme.signal
        opacity: host.item && host.item.awayFromHome ? (host.item.facePinned ? 0.85 : 0.4) : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
        Accessible.ignored: true
    }
}
