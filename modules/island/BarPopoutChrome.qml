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
    property bool showInk: !showDots      // the seam's pass sets false: the stage's foreground pass owns the one ink layer

    readonly property var bar: popouts.bar
    readonly property var fl: panel.flares || popouts.flares
    readonly property real padL: fl && fl.left > 0 ? fl.left : 0
    readonly property real padR: fl && fl.right > 0 ? fl.right : 0
    readonly property real room: 2 + (popouts.swell ? Math.ceil(Ui.swellRoom) : 0)      // the rim swells with the screen frame
    readonly property real boxX: Math.max(0, Math.floor(panel.x - padL) - room)
    readonly property real boxRight: Math.min(popouts.width, Math.ceil(panel.x + panel.width + padR) + room)
    readonly property real minY: Math.max(0, Math.floor(popouts.isBottom ? panel.y : (popouts.edgeLine - popouts.clipReach)) - room)
    readonly property real maxY: Math.min(popouts.height, Math.ceil(popouts.isBottom ? (popouts.edgeLine + popouts.clipReach) : (panel.y + panel.height)) + room)
    readonly property real half: panel.half || 0      // PopoutGrow.half: the rim sits on the drawn line
    readonly property var localFl: {                  // the shoulders' feet are in stage coordinates: move them into this box
        if (!fl) return fl
        const at = s => s ? Object.assign({}, s, { hx: s.hx - boxX }) : s
        return Object.assign({}, fl, { leftShoulder: at(fl.leftShoulder), rightShoulder: at(fl.rightShoulder) })
    }
    readonly property var localSvg: !(dotsActive || rimActive) ? ({ fill: "", stroke: "" }) : M.panelSvg(panel.x + half - boxX, panel.y - minY + (popouts.isBottom || popouts.detached ? half : 0), panel.width - 2 * half, panel.height - half * (popouts.detached ? 2 : 1), popouts.edgeLine - minY, popouts.effOverlap, fl && fl.left > 0 ? fl.left + half : 0, fl && fl.right > 0 ? fl.right + half : 0, popouts.corner, popouts.isBottom, localFl, popouts.chamfered)
    readonly property var dotCfg: bar && bar.dotSettings ? bar.dotSettings : ({})
    readonly property real bw: popouts.line.on ? Math.max(1.25, popouts.line.width) : 0
    readonly property point dotPt: bar && bar.dotPointer !== undefined ? bar.dotPointer : Qt.point(-1, -1)
    readonly property bool dotsActive: Boolean(showDots && bar && bar.dotEnabled && dotCfg.dotFlip !== true && popouts.reveal > 0 && panel.width > 0)
    // the panel rect in this item's coordinates (the chrome box starts at boxX/minY)
    readonly property real panelLX: panel.x - boxX
    readonly property real panelLY: panel.y - minY
    // the foreground pass (showDots: false) owns the one PointerInkLayer; the background pass reads it through this peer
    readonly property Item inkLayer: inkLoader.item
    readonly property var peer: {
        const kids = parent ? parent.children : []
        for (let i = 0; i < kids.length; i++) {
            const c = kids[i]
            if (c !== root && c.inkLayer !== undefined && c.showDots === false && c.popouts === root.popouts) return c
        }
        return null
    }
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

    // background pass: the global layout.inkBackdrop silk inside the panel, under the page. Loaded by URL: qs.modules.bento
    // already imports qs.modules.island, so a module import here would be circular.
    Loader {
        id: silkLoader
        x: root.panelLX + 1; y: root.panelLY + 1
        width: Math.max(0, root.panel.width - 2); height: Math.max(0, root.panel.height - 2)
        clip: true
        // kept until the close has finished, so the silk leaves with the panel's own fade/slide instead of before it
        // an activity pop-up is too small for it: behind two lines of text the silk only reads as a smudge
        readonly property bool want: root.showDots && root.popouts.reveal > 0 && root.popouts.shownName !== "activity"
        onWantChanged: want ? setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false }) : setSource("")
        Component.onCompleted: if (want) setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false })
        onLoaded: {
            const it = item
            it.showAmbientOrb = false
            it.edgeMarks = Qt.binding(() => !root.popouts.detached)
            it.openEdge = Qt.binding(() => root.popouts.detached ? "" : root.popouts.isBottom ? "bottom" : "top")
            it.silkOpacity = Qt.binding(() => root.popouts.detached ? 0.14 : 0.28)
            it.useExternalPointer = true
            it.shown = Qt.binding(() => root.popouts.reveal > 0.05)
            it.cornerRadius = Qt.binding(() => root.popouts.corner || 8)
            it.extMousePos = Qt.binding(() => root.peer && root.peer.inkLayer ? Qt.vector2d(root.peer.inkLayer.pointerPos.x - 1, root.peer.inkLayer.pointerPos.y - 1) : Qt.vector2d(-999, -999))
            it.extMouseStrength = Qt.binding(() => root.peer && root.peer.inkLayer ? root.peer.inkLayer.pointerStrength : 0)
        }
    }

    PrismRim {
        anchors.fill: parent
        visible: root.rimActive
        active: root.rimActive
        path: root.localSvg.stroke
        swell: root.popouts.swell ? Object.assign({}, root.popouts.swell, { x: root.popouts.swell.x + root.boxX }) : null
        swellBox: Qt.rect(root.panelLX, root.popouts.edgeLine - root.minY, root.panel.width, root.popouts.isBottom ? root.panel.y - root.popouts.edgeLine : root.panel.y + root.panel.height - root.popouts.edgeLine)
        rimWidth: root.bw
        windowOrigin: root.bar && root.bar.windowOrigin !== undefined ? root.bar.windowOrigin : Qt.point(0, 0)
    }

    // foreground pass: the one pointer ink wake over the panel (layout.pointerInk)
    Loader {
        id: inkLoader
        active: root.showInk
        x: root.panelLX; y: root.panelLY
        width: root.panel.width; height: root.panel.height
        z: 55
        sourceComponent: PointerInkLayer { active: root.popouts.open && root.popouts.reveal > 0.1 }
    }
}
