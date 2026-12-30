import QtQuick
import qs.services

// BentoMouthGap — the 1px connector under a non-morphing Bento panel, extracted from BentoControlCenter (ceiling trim).
Item {
    id: gap
    required property var host
    readonly property var slab: host.boxItem
    visible: host.gap > 0 && !host.morph
    x: Math.round(Math.max(16, Math.min(host.boxW - 16, host.bar.bentoAnchorX - host.boxX))) + host.room
    y: host.roomTop + (host.opensUp ? slab.height : 0)
    width: 1
    height: host.gap
    Rectangle { anchors.fill: parent; color: Theme.decor }
}
