pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// WorkspaceMini — a scaled-down screen for one workspace (sandbox miniLayout): the wallpaper under a 35 % base wash,
// the work area as a dashed zone, and every real Hyprland client at its real position and size.
Item {
    id: mini
    property int wsId: -1
    property var clients: []
    property var screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
    property var reserved: [0, 0, 0, 0]
    property string wallpaper: ""
    property string focusedAddress: ""
    property string liftedAddress: ""
    property bool showTitles: false
    property bool interactive: false
    property int capture: 0             // passed to MiniWindow.capture
    property Item space: null
    signal grabbed(var rect, Item source, real x, real y)
    signal dragged(real x, real y)
    signal dropped()
    signal cancelled()
    signal middleClicked(string addr)

    readonly property var rects: OM.miniRects(mini.clients, mini.wsId, mini.screenRect, mini.width)
    readonly property var zone: OM.zoneRect(mini.screenRect, mini.width, mini.reserved)
    implicitHeight: OM.miniHeight(mini.screenRect, mini.width)
    height: implicitHeight
    clip: true

    Rectangle { anchors.fill: parent; color: Theme.base }
    Image {
        anchors.fill: parent
        visible: mini.wallpaper !== ""
        source: mini.wallpaper ? "file://" + mini.wallpaper : ""
        sourceSize.width: 480
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
    }
    Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35) }
    CutShape {
        x: mini.zone.x; y: mini.zone.y; width: mini.zone.w; height: mini.zone.h
        dashed: true
        fill: "transparent"
        stroke: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.09)
    }
    Repeater {
        model: mini.rects
        MiniWindow {
            required property var modelData
            rect: modelData
            focused: modelData.addr !== "" && modelData.addr === mini.focusedAddress
            lifted: modelData.addr !== "" && modelData.addr === mini.liftedAddress
            showTitle: mini.showTitles
            interactive: mini.interactive
            capture: mini.capture
            hoverLift: mini.showTitles
            space: mini.space
            onGrabbed: (r, src, x, y) => mini.grabbed(r, src, x, y)
            onDragged: (x, y) => mini.dragged(x, y)
            onDropped: mini.dropped()
            onCancelled: mini.cancelled()
            onMiddleClicked: a => mini.middleClicked(a)
        }
    }
}
