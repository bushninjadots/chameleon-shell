pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM
import "../../components/FileUrl.js" as FileUrl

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
    property string landingAddress: ""  // dropped elsewhere, not moved by Hyprland yet: stays faded
    property bool showTitles: false
    property bool interactive: false
    property int capture: 0             // passed to MiniWindow.capture
    property Item space: null
    signal grabbed(var rect, Item source, real x, real y)
    signal dragged(real x, real y)
    signal dropped()
    signal cancelled()
    signal middleClicked(string addr)
    signal pointed(string addr, bool on)

    readonly property var rects: OM.miniRects(mini.clients, mini.wsId, mini.screenRect, mini.width)
    property string heldAddr: ""        // the window under a press / drag: losing it from the model cancels the drag
    readonly property var zone: OM.zoneRect(mini.screenRect, mini.width, mini.reserved)
    implicitHeight: OM.miniHeight(mini.screenRect, mini.width)
    height: implicitHeight
    clip: true

    Rectangle { anchors.fill: parent; color: Theme.base }
    Image {
        anchors.fill: parent
        visible: mini.wallpaper !== ""
        source: FileUrl.of(mini.wallpaper)
        sourceSize.width: 960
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
    // One stable delegate per window, keyed by address: a client-list publish (a title change re-queries every client)
    // updates the rect fields in place instead of rebuilding every MiniWindow, so a press or drag in progress survives.
    readonly property var rectFields: ["addr", "title", "cls", "x", "y", "w", "h", "z", "hidden", "floating", "tr", "bl"]
    function syncWindows() {
        const list = mini.rects || [], want = ({})
        for (let i = 0; i < list.length; i++) want[OM.rectKey(list[i], i)] = list[i]
        let lost = false
        for (let i = winModel.count - 1; i >= 0; i--) {
            const key = winModel.get(i).key, r = want[key]
            if (r === undefined) {
                if (key.charAt(0) !== "#" && (key === mini.heldAddr || key === mini.liftedAddress)) lost = true
                winModel.remove(i)
                continue
            }
            const cur = winModel.get(i)
            for (const f of mini.rectFields) if (cur[f] !== r[f]) winModel.setProperty(i, f, r[f])
            delete want[key]
        }
        for (const key in want) winModel.append(Object.assign({ key: key }, want[key]))
        if (lost) { mini.heldAddr = ""; mini.cancelled() }
    }
    onRectsChanged: mini.syncWindows()
    Component.onCompleted: mini.syncWindows()
    ListModel { id: winModel }

    Repeater {
        model: winModel
        MiniWindow {
            id: win
            required property var model
            rect: ({ addr: win.model.addr, title: win.model.title, cls: win.model.cls, x: win.model.x, y: win.model.y,
                     w: win.model.w, h: win.model.h, z: win.model.z, hidden: win.model.hidden, floating: win.model.floating,
                     tr: win.model.tr, bl: win.model.bl })
            focused: win.rect.addr !== "" && win.rect.addr === mini.focusedAddress
            lifted: win.rect.addr !== "" && (win.rect.addr === mini.liftedAddress || win.rect.addr === mini.landingAddress)
            showTitle: mini.showTitles
            interactive: mini.interactive
            capture: mini.capture
            hoverLift: mini.showTitles
            space: mini.space
            onGrabbed: (r, src, x, y) => { mini.heldAddr = String(r.addr || ""); mini.grabbed(r, src, x, y) }
            onDragged: (x, y) => mini.dragged(x, y)
            onDropped: { mini.heldAddr = ""; mini.dropped() }
            onCancelled: { mini.heldAddr = ""; mini.cancelled() }
            onPointed: on => mini.pointed(win.rect.addr, on)
            onMiddleClicked: a => mini.middleClicked(a)
        }
    }
}
