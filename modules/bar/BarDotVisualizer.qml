import QtQuick
import qs.services
import qs.components

DotVisualizer {
    id: effect
    required property var bar
    required property var chassis
    property bool onBezel: false
    readonly property var settings: bar.dotSettings
    // Hosts on the plate span the bar window vertically so the strip can reach a live tab or notch tip.
    property real sceneX: chassis.x
    property real sceneY: chassis.y
    height: onBezel ? bar.height : chassis.height
    y: onBezel ? -sceneY : 0
    width: chassis.width
    aperture: onBezel
    outline: onBezel ? (contour.item?.cut(0) ?? "") : chassis.pathFor(0)
    visible: bar.dotEnabled || lift > 0.005 || audioMoving
    hostVisible: true            // the bar only loads this while its chassis shows; see DotVisualizer.hostVisible
    outlineOffset: onBezel ? Qt.point(-sceneX, -bar.screenOriginY) : Qt.point(0, 0)
    fromTop: bar.isBottom !== (settings.dotFlip === true)
    pointerX: bar.dotPointer.x - sceneX
    pointerInside: pointerX >= 0 && pointerX < width && bar.dotPointer.y >= sceneY + y && bar.dotPointer.y < sceneY + y + height
    intensity: settings.dotIntensity ?? 0.65
    levels: bar.dotPlaying ? AudioService.spectrum : []
    edgeInset: onBezel ? 2 : Math.max(2, 1 + (chassis.borderMode === "double-bevel" ? chassis.bevelInset : chassis.borderSize))
    maxLift: Math.min(18, Math.max(5, bar.barH * 0.6))
    readonly property bool popoutMask: Boolean(bar.popouts && bar.popouts.reveal > 0.85 && bar.popouts.hostCoversPanel && settings.dotFlip !== true)
    readonly property bool popoutOverIsland: Boolean(bar.popouts && bar.popouts.reveal > 0.85 && !bar.popouts.hostCoversPanel && bar.popouts.hostBounds && bar.popouts.hostBounds.item === chassis && settings.dotFlip !== true)
    readonly property bool bentoMask: Boolean(bar.bentoView !== "" && bar.bentoPanel && bar.bentoPanel.openT > 0.85 && settings.dotFlip !== true)
    skipX1: popoutOverIsland ? -12 : popoutMask ? (bar.popouts.mouthX1 + 10 - sceneX) : bentoMask ? (bar.bentoPanel.mouthX1 + 10 - sceneX) : -1
    skipX2: popoutOverIsland ? (width + 12) : popoutMask ? (bar.popouts.mouthX2 - 10 - sceneX) : bentoMask ? (bar.bentoPanel.mouthX2 - 10 - sceneX) : -1
    skipFade: 14

    Loader {
        id: contour
        active: effect.onBezel && !!effect.bar.screen
        sourceComponent: BezelContour {
            width: effect.bar.screen?.width ?? 0
            height: effect.bar.screen?.height ?? 0
            outputName: effect.bar.outputName
        }
    }
}
