pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "../../../services/frame/WindowFill.js" as Fill

// FrameOver — the widgets of the screen frame over a full-screen window. That covers the frame, so they stay away until the
// pointer is pushed against an edge one of them lives on; then they come out of the screen's own edge in that window's colours,
// and go back a moment after the pointer leaves them. Never over a game. No window of ours exists until then (one more on top
// would cost a film its direct path to the screen); the pointer is asked for five times a second (FrameSense.edgers).
Scope {
    id: root
    required property var screen
    required property string outputName
    required property var widgets
    required property var edges                   // where they live on the frame
    readonly property var full: {
        const w = Hypr.activeWindow, m = screen ? Hyprland.monitorFor(screen) : null
        return w && m && w.fullscreen >= 2 && w.monitor === m.id ? w : null
    }
    readonly property bool watching: WindowMatch.overFull && widgets.length > 0 && full !== null && !GameService.playing && !WidgetLayoutService.editMode
    property bool open: false                     // the window is there
    property bool out: false                      // and the widgets are asked for
    property int leans: 0
    property var layer: null

    UsersDemand { service: WindowRoom; active: WindowMatch.overFull && root.widgets.length > 0 }      // it hears of full screen that way
    property bool _asks: false
    function _ask(on) { if (on === _asks) return; _asks = on; FrameSense.edgers += on ? 1 : -1 }
    onWatchingChanged: { leans = 0; _ask(watching); if (!watching) { out = false; open = false; WindowMatch.hide(outputName) } }
    Component.onCompleted: _ask(watching)
    Component.onDestruction: { _ask(false); if (open) WindowMatch.hide(outputName) }

    Timer {
        interval: 200; repeat: true
        running: root.watching
        onTriggered: {
            const g = FrameSense.pointer, W = root.screen.width, H = root.screen.height
            const p = g && g.x >= root.screen.x && g.x < root.screen.x + W && g.y >= root.screen.y && g.y < root.screen.y + H ? { x: g.x - root.screen.x, y: g.y - root.screen.y } : null
            if (!root.out) {
                root.leans = Fill.pushed(p, W, H, root.edges) ? root.leans + 1 : 0
                if (root.leans >= 2) root.come()
            } else if (p && Fill.stays(p, W, H, root.edges, root.layer?.boxes ?? [])) { root.leans = 0; gone.stop() }
            else if (!gone.running) gone.start()
        }
    }
    Timer { id: gone; interval: 900; onTriggered: { root.out = false; root.leans = 0; close.restart() } }
    Timer { id: close; interval: Math.max(1, Theme.animMs(520)); onTriggered: if (!root.out) { root.open = false; WindowMatch.hide(root.outputName) } }
    // its colours are read before anything of ours lies on top
    Timer { id: late; interval: 700; onTriggered: root.reveal() }
    readonly property bool ready: WindowMatch.ready(outputName)
    onReadyChanged: if (ready && late.running) reveal()
    function reveal() { late.stop(); if (!watching) return; open = true; out = true }
    function come() {
        leans = 0
        if (late.running) return
        close.stop()
        if (open) { out = true; return }
        const w = full
        WindowMatch.show(outputName, { address: w.address, title: w.title || "", x: w.at[0], y: w.at[1], w: w.size[0], h: w.size[1], over: true })
        late.restart()
        if (ready) reveal()
    }

    LazyLoader {
        active: root.open
        PanelWindow {
            id: win
            screen: root.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "chameleon-frame-over"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { regions: panels.regions }
            readonly property var boxes: panels.boxes
            Component.onCompleted: root.layer = win
            Component.onDestruction: root.layer = null
            BezelContour { id: contour; bare: true; width: win.width; height: win.height; outputName: root.outputName }
            BezelPaint { id: paint; contour: contour }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillRule: ShapePath.OddEvenFill
                    fillColor: paint.plateColor
                    strokeColor: "transparent"
                    PathSvg { path: win.width > 0 ? "M 0 0 L " + win.width + " 0 L " + win.width + " " + win.height + " L 0 " + win.height + " Z " + contour.cut(0) : "" }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: paint.rimColor; strokeWidth: paint.finish.borderWidth
                    PathSvg { path: win.width > 0 && paint.finish.border !== "none" ? contour.cut(paint.finish.borderWidth / 2) : "" }
                }
            }
            FramePanels { id: panels; anchors.fill: parent; screen: root.screen; outputName: root.outputName; outline: contour; ground: paint.plateBottom; folded: !root.out }
        }
    }
}
