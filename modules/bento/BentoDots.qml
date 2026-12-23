import QtQuick
import qs.services
import qs.components

// BentoDots — the bar's reactive dot field continued into the Control Center (from BentoControlCenter, size limit).
Item {
    id: root
    required property var pop
    property bool pointerInside: false
    property real clipTop: 0          // the row under the bar's edge belongs to the bar (BentoSeam)
    y: clipTop
    width: pop.implicitWidth; height: pop.implicitHeight - y
    clip: y > 0
    DotVisualizer {
        readonly property var dotCfg: root.pop.bar && root.pop.bar.dotSettings ? root.pop.bar.dotSettings : ({})
        readonly property bool activeDots: Boolean(root.pop.morph && root.pop.bar && root.pop.bar.dotEnabled && dotCfg.dotFlip !== true)
        visible: activeDots
        y: -root.clipTop; width: root.pop.implicitWidth; height: root.pop.implicitHeight
        opacity: root.pop.revealAlpha
        outline: activeDots ? root.pop.outlineAt(root.pop.margin, root.pop.panelW, root.pop.boxItem.height, root.pop.st.s, root.pop.st.br).fill : ""
        fromTop: root.pop.opensUp
        pointerX: root.pop.dotPointer.x; pointerY: root.pop.dotPointer.y
        pointerInside: root.pointerInside
        intensity: dotCfg.dotIntensity ?? 0.65
        levels: AudioService.spectrum
        edgeInset: Math.max(2, 1 + (root.pop.line.on ? root.pop.line.width : 0))   // the drawn line (frame finish when fused)
        maxLift: Math.min(18, Math.max(5, (root.pop.bar.barH || 30) * 0.6))
        sideFade: 0; sandbox: true
        cascadeStartY: root.pop.topPad
        cascadeH: root.pop.morph && !root.pop.opensUp ? Math.min(110, Math.max(56, root.pop.boxItem.height * 0.24)) : 0
        transform: [
            Scale { origin.y: root.pop.implicitHeight / 2; yScale: root.pop.opensUp ? -1 : 1 },
            Scale { origin.x: root.pop.growAnchorX; origin.y: root.pop.growAnchorY; xScale: root.pop.growXScale; yScale: root.pop.growYScale }
        ]
    }
}
