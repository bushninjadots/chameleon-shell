import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "../inkwell"
import "../notes"
import "../inkwell/Inkwell.js" as I

// AshLayer — a window behind every other for a figure that rises from the ash along the bottom edge of the desktop: SleeperLayer and
// CybergirlLayer. The bottom edge notices the pointer, and so does the figure while it is up; everywhere else, on desktop
// widgets and on the music player's cover, clicks and the pointer go through. The figure has near(), touch(), away() and disturb().
// AlbumInkLayer is a `guest`: it leaves the bottom edge to the figure of ash, and gets it when there is none or it steps aside.
PanelWindow {
    id: win
    required property var figure
    property rect reach                                   // where the figure feels the pointer; empty while it is ash
    readonly property real floor: ShellState.bottomBarReservedHeight
    readonly property real strip: 64                       // the bottom edge that notices the pointer (nothing is drawn there)
    property bool guest: false
    property bool edged: true                              // it has a use for the bottom edge
    readonly property bool aside: !guest && AlbumInk.instead                // the album cover has its place while music plays
    readonly property bool keeper: !guest && !aside && visible
    readonly property int edge: aside || !edged || (guest && AlbumInk.keepers > 0) ? 0 : strip
    readonly property var widgets: WidgetLayoutService.widgetsFor(screen ? screen.name : "")
    onKeeperChanged: AlbumInk.keep(win, win.keeper)
    Component.onCompleted: AlbumInk.keep(win, win.keeper)
    Component.onDestruction: AlbumInk.keep(win, false)
    // aside: it fades out, and an invisible figure costs nothing
    Binding { target: win.figure; property: "visible"; value: win.figure.opacity > 0 }
    Binding { target: win.figure; property: "opacity"; value: win.present }
    property real present: aside ? 0 : 1
    Behavior on present { NumberAnimation { duration: Theme.animMs(900) } }
    NotesInsets { id: ins; screen: win.screen }   // the free area between bars and bezel, plus 8 px
    // the music player's small cover lies in front of the figure, and keeps its pointer: x, y, r
    readonly property vector4d cover: {
        const spot = I.place(InkwellState.cfg.place), kind = I.closedKind(InkwellState.cfg.closed)
        if (!InkwellState.enabled || spot.top || kind === "hidden") return Qt.vector4d(0, 0, 0, 0)
        const r = kind === "drop" ? I.DROP : I.restRadius(InkwellState.cfg.size), out = I.MARGIN + (kind === "drop" ? I.GROWN : r)
        const a = ins.left - 8, b = ins.right - 8
        return Qt.vector4d(spot.middle ? (width + a - b) / 2 : spot.right ? width - b - out : a + out, height - ins.bottom + 8 - out, r + 1, 0)
    }
    anchors { bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        y: win.figure.height - win.edge; width: win.width; height: win.edge
        Region { x: Math.round(win.reach.x); y: Math.round(win.reach.y); width: Math.round(win.reach.width); height: Math.round(win.reach.height) }
        Region {
            intersection: Intersection.Subtract; shape: RegionShape.Ellipse
            x: Math.round(win.cover.x - win.cover.z); y: Math.round(win.cover.y - win.cover.z); width: Math.round(win.cover.z * 2); height: width
        }
        Region { intersection: Intersection.Subtract; regions: widgetHoles.instances }
    }
    Variants {
        id: widgetHoles
        model: win.widgets
        Region {
            required property var modelData
            x: modelData.x; y: modelData.y - ((win.screen ? win.screen.height : win.height) - win.height); width: modelData.w; height: modelData.h
        }
    }

    HoverHandler {
        onPointChanged: {
            const p = point.position
            if (!hovered) { win.figure.away(); return }
            win.figure.touch(p.x, p.y)
            const low = p.y > win.figure.height - win.strip
            if (low && !win.guest) AlbumInk.called(win.screen ? win.screen.name : "")
            if (low || win.figure.near(p.x, p.y)) win.figure.disturb()
        }
        onHoveredChanged: if (!hovered) win.figure.away()
    }
}
