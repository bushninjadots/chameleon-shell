import QtQuick
import qs.services
import "../bar/BarGeometry.js" as BarGeometry
import "../../services/shadow/ShadowLook.js" as SL

// ApartSums — what each layer is like now, in a few words (ApartMath.LAYERS, in that order).
QtObject {
    property bool active: true
    readonly property var layout: ShellState.layout || ({})
    function minutes(s) { return s % 60 ? qsTr("%1 s").arg(s) : qsTr("%1 min").arg(s / 60) }
    readonly property string machine: NightLightService.enabled ? qsTr("Night light on") : !IdleService.works ? qsTr("Locking, privacy, undo") : IdleService.lock > 0 ? qsTr("Locks after %1").arg(minutes(IdleService.lock)) : qsTr("Never locks by itself")
    readonly property string wall: (layout.wallProcedural || "") !== "" ? qsTr("Drawn by the shell")
        : WallpaperService.current ? WallpaperService.current.split("/").pop().replace(/\.[a-z0-9]+$/i, "").replace(/[-_]+/g, " ") : qsTr("None")
    readonly property int widgetCount: WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length
    readonly property int hanging: WidgetLayoutService.frameWidgets(WidgetLayoutService.focusedOutput).length
    readonly property string widgets: widgetCount === 0 ? qsTr("None yet") : hanging === widgetCount ? qsTr("%1 in the screen frame").arg(hanging) : qsTr("%1 on the desktop").arg(widgetCount - hanging)
    readonly property string windows: ({ scrolling: qsTr("A strip that scrolls"), master: qsTr("One big window") })[(ShellState.hypr || {}).layout] || qsTr("Each new one halves the room")
    readonly property var top: BarGeometry.metrics(ShellState.bar("top"), false, {}, ShellState.barInFrame("top"))
    readonly property string bar: (layout.barStyle || "classic") !== "classic" ? String(layout.barStyle).replace(/^./, c => c.toUpperCase())
        : !top.active ? qsTr("Hidden")
        : (({ islands: qsTr("Islands"), pill: qsTr("One pill"), full: qsTr("Full width"), notch: qsTr("Notch"), cutout: qsTr("Cutout"), frameless: qsTr("No background"), "pill-only": qsTr("Only a pill") })[top.shape] || top.shape) + ", " + top.height + " px"
    readonly property string panels: qsTr("Search, controls, music, games")
    readonly property string shadow: ({ off: qsTr("no shadows"), soft: qsTr("soft shadows"), halo: qsTr("halo"), hard: qsTr("hard shadows"), auto: qsTr("shadows by themselves") })[SL.look((Shadows.cfg || {}).look)]
    readonly property string light: (Theme.base.hslLightness < 0.5 ? qsTr("Dark") : qsTr("Light")) + ", " + shadow
    readonly property var all: active ? [machine, wall, widgets, windows, bar, panels, light] : ["", "", "", "", "", "", ""]
    Component.onCompleted: IdleService.check()
}
