import QtQuick
import QtQuick.Effects
import qs.services
import "../../services/theme/Contrast.js" as Contrast

// BarInkVeil — a fill-less bar island (frameless bar, or fill "none") has its labels straight on the wallpaper. This
// lays a feathered base-colour veil under the island, only as strong as the wall patch right under it needs for
// Theme.text to reach 4.5:1 on its worst cell (WallZonesService grid, Contrast.framelessPlan): none on calm dark walls.
// hudContrast "dark" / "light" mean the user picked bare ink: no veil.
RectangularShadow {
    id: veil
    required property var bar
    required property Item chassis
    property real sceneX: chassis.x       // the island in bar-window coordinates
    property real sceneY: chassis.y

    readonly property var scr: bar ? bar.screen : null
    readonly property real _sw: scr && scr.width > 0 ? scr.width : 1920
    readonly property real _sh: scr && scr.height > 0 ? scr.height : 1080
    readonly property bool wanted: Theme.hudContrast === "auto" || Theme.hudContrast === "scrim"
    readonly property var stats: WallZonesService.rectStats(sceneX / _sw, ((bar ? bar.screenOriginY : 0) + sceneY) / _sh,
        chassis.width / _sw, chassis.height / _sh, Theme.zoneLuma("center"))
    readonly property var plan: wanted ? Contrast.framelessPlan(stats, Theme.text, Theme.base, 4.5, 0.82, true) : null
    readonly property real alpha: !plan ? 0 : Theme.hudContrast === "scrim" ? Math.max(plan.alpha, 0.6) : plan.alpha

    visible: alpha > 0.01
    x: 2; y: 2
    width: chassis.width - 4; height: chassis.height - 4
    radius: Math.min(height / 2, 14); blur: 18; spread: 2
    cached: true
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, alpha)
    Behavior on color { ColorAnimation { duration: Theme.animMs(420); easing.type: Easing.OutCubic } }
    Accessible.ignored: true
}
