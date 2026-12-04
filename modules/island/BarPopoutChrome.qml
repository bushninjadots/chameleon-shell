pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "BarPopoutMath.js" as M

// BarPopoutChrome — continues the bar's reactive DotVisualizer and PrismRim around an opened popout island.
Item {
    id: root
    required property var popouts
    required property Item panel
    property bool showDots: true
    property bool showRim: true

    readonly property var bar: popouts.bar
    readonly property var fl: popouts.flares
    readonly property real padL: fl && fl.left > 0 ? fl.left : 0
    readonly property real padR: fl && fl.right > 0 ? fl.right : 0
    readonly property real boxX: Math.max(0, Math.floor(panel.x - padL) - 2)
    readonly property real boxRight: Math.min(popouts.width, Math.ceil(panel.x + panel.width + padR) + 2)
    readonly property real minY: Math.max(0, Math.floor(popouts.isBottom ? panel.y : (popouts.barEdge - popouts.effOverlap)) - 2)
    readonly property real maxY: Math.min(popouts.height, Math.ceil(popouts.isBottom ? (popouts.barEdge + popouts.effOverlap) : (panel.y + panel.height)) + 2)
    readonly property var localSvg: M.panelSvg(panel.x - boxX, panel.y - minY, panel.width, panel.height, popouts.barEdge - minY, popouts.effOverlap, fl ? fl.left : 0, fl ? fl.right : 0, popouts.corner, popouts.isBottom, fl, popouts.chamfered)
    readonly property var dotCfg: bar && bar.dotSettings ? bar.dotSettings : ({})
    readonly property real bw: popouts.line.on ? Math.max(1.25, popouts.line.width) : 0
    readonly property point dotPt: bar && bar.dotPointer !== undefined ? bar.dotPointer : Qt.point(-1, -1)
    readonly property bool dotsActive: Boolean(showDots && bar && bar.dotEnabled && dotCfg.dotFlip !== true && popouts.reveal > 0 && panel.width > 0)
    readonly property bool rimActive: Boolean(showRim && bar && bar.prismRimOn && popouts.reveal > 0 && popouts.line.on && panel.width > 0)

    x: boxX
    y: minY
    width: Math.max(1, boxRight - boxX)
    height: Math.max(1, maxY - minY)

    DotVisualizer {
        anchors.fill: parent
        visible: root.dotsActive
        outline: root.dotsActive ? root.localSvg.fill : ""
        fromTop: root.bar ? (root.popouts.isBottom !== (root.dotCfg.dotFlip === true)) : false
        pointerX: root.dotPt.x >= 0 ? (root.dotPt.x - root.boxX) : -1
        pointerY: root.dotPt.y >= 0 ? (root.dotPt.y - root.minY) : -1
        pointerInside: root.dotPt.x >= root.boxX && root.dotPt.x < root.boxX + root.width && root.dotPt.y >= root.minY && root.dotPt.y < root.minY + root.height
        intensity: root.dotCfg.dotIntensity ?? 0.65
        levels: root.dotsActive ? AudioService.spectrum : []
        edgeInset: Math.max(2, 1 + (root.popouts.line.on ? root.popouts.line.width : 0))   // the drawn line (frame finish when fused)
        maxLift: Math.min(18, Math.max(5, (root.bar ? root.bar.barH : 30) * 0.6))
        sideFade: 0
        sandbox: Boolean(root.popouts.hostCoversPanel)
        cascadeStartY: root.popouts.isBottom ? 0 : Math.max(0, root.popouts.barEdge - root.minY)
        cascadeH: root.popouts.hostCoversPanel && !root.popouts.isBottom ? Math.min(104, Math.max(48, root.panel.height * 0.38)) : 0
    }

    PrismRim {
        anchors.fill: parent
        visible: root.rimActive
        active: root.rimActive
        path: root.localSvg.stroke
        rimWidth: root.bw
        windowOrigin: root.bar && root.bar.windowOrigin !== undefined ? root.bar.windowOrigin : Qt.point(0, 0)
    }
}
