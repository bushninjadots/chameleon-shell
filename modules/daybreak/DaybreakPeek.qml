pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.overview
import "../../components/BorderFinish.js" as BF

// DaybreakPeek — hosts modules/overview/WorkspacePeek for the Daybreak / Faultline bars: a click-through popup hung
// off the bar content on the screen side (below a top bar, above a bottom one, beside a vertical one), as long as
// the bar and one peek wide. It follows host.peekWs / peekX / peekY (DaybreakBarContent.hoverWs) and holds Hypr's
// window list (Hypr.windowUsers) only while a peek is wanted.
PopupWindow {
    id: pop
    required property Item host

    readonly property string edge: pop.host.edge
    readonly property bool vertical: pop.host.vertical
    readonly property real gap: 6
    readonly property bool wanted: pop.host.peekWs > 0 && pop.host.visible
    property int lastWs: -1
    property bool holding: false

    function sync() {
        if (pop.wanted) pop.lastWs = pop.host.peekWs
        if (pop.wanted && !pop.holding) { pop.holding = true; Hypr.windowUsers += 1; Hypr.refreshWindows() }
        else if (!pop.wanted && pop.holding) { pop.holding = false; Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1) }
    }
    onWantedChanged: pop.sync()
    Connections { target: pop.host; function onPeekWsChanged() { pop.sync() } }
    Component.onDestruction: if (pop.holding) Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)

    readonly property int side: pop.edge === "top" ? Edges.Bottom : pop.edge === "bottom" ? Edges.Top
                              : pop.edge === "left" ? Edges.Right : Edges.Left
    anchor.item: pop.host
    anchor.edges: pop.side
    anchor.gravity: pop.side
    implicitWidth: pop.vertical ? peek.width + pop.gap * 2 : Math.max(peek.width + pop.gap * 2, pop.host.width)
    implicitHeight: pop.vertical ? Math.max(peek.height + pop.gap * 2, pop.host.height) : peek.height + pop.gap * 2
    visible: pop.wanted || peek.opacity > 0
    color: "transparent"
    mask: Region {}

    readonly property var scr: pop.host.screen
    readonly property var mon: pop.scr ? Hyprland.monitorFor(pop.scr) : null
    readonly property var monReserved: pop.mon && pop.mon.lastIpcObject && Array.isArray(pop.mon.lastIpcObject.reserved)
                                       ? pop.mon.lastIpcObject.reserved : [0, 0, 0, 0]
    readonly property var globalGeo: ShellState.geometry.global || ({})
    readonly property bool faultline: ShellState.layout.skin === "faultline" || globalGeo.border === "none"
    readonly property string peekBorderMode: faultline ? "none" : BF.panelBorder(globalGeo.border || "hairline")
    readonly property real peekChamfer: faultline ? 0 : Math.min(8, Math.max(0, Number(globalGeo.chamferSize ?? 0)))

    WorkspacePeek {
        id: peek
        shown: pop.wanted
        wsId: pop.lastWs
        fromBelow: pop.edge === "bottom"
        clients: Hypr.clients || []
        wallpaper: WallpaperService.current
        reserved: pop.monReserved
        screenRect: pop.scr ? { x: pop.scr.x, y: pop.scr.y, w: pop.scr.width, h: pop.scr.height } : { x: 0, y: 0, w: 1920, h: 1080 }
        targetX: pop.vertical ? pop.gap : Math.max(0, Math.min(pop.width - peek.width, pop.host.peekX - peek.width / 2))
        targetY: pop.vertical ? Math.max(0, Math.min(pop.height - peek.height, pop.host.peekY - peek.height / 2)) : pop.gap
        borderless: pop.faultline || pop.peekBorderMode === "none"
        chamfer: pop.peekChamfer
        chamferBl: pop.peekChamfer
        cornerRadius: pop.faultline || pop.peekChamfer > 0 ? 0 : Math.min(8, Math.max(0, Number(pop.globalGeo.cornerRadius ?? 8)))
        borderWidth: pop.peekBorderMode === "none" ? 0 : Math.max(0, Number(pop.globalGeo.borderSize ?? 1))
        borderColor: pop.peekBorderMode === "none" ? "transparent"
            : pop.globalGeo.borderColor ? Theme.namedColor(pop.globalGeo.borderColor, Theme.decor)
            : (pop.peekBorderMode === "accent" || pop.peekBorderMode === "glow") ? Theme.namedColor(pop.globalGeo.accent || "", Theme.decor)
            : Theme.hairline
        borderDashed: pop.peekBorderMode === "dashed"
        bgOpacity: Math.max(0.84, Number(pop.globalGeo.opacity ?? 0.92))
    }
}
