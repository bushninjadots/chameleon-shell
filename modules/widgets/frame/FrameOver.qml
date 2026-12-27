pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "../../../services/frame/WindowFill.js" as Fill

// FrameOver — the widgets of the screen frame over a window. The window keeps all of its room: each widget lies on a soft patch
// of that window's own colour which melts into it, without a line or a bay.
//   guest   a window that has the display to itself. They lie over it all the time, and step aside for the pointer, so what is
//           under them can be read and clicked. Pushed against their edge, the pointer gets hold of them.
//   full    a full-screen one. They stay away until that push. Never over a game.
// The surface is only as large as the widgets, or every tick of a clock would have the whole screen drawn again. Over full screen
// none exists until it is asked for (one more on top would cost a film its direct path to the screen), but it is loaded by then.
Scope {
    id: root
    required property var screen
    required property string outputName
    required property var widgets
    required property var edges                   // where they live on the frame
    required property var guest
    readonly property var full: {
        const w = Hypr.activeWindow, m = screen ? Hyprland.monitorFor(screen) : null
        return w && m && w.fullscreen >= 2 && w.monitor === m.id && WindowMatch.seatFor(w.class) !== "none" ? w : null
    }
    readonly property bool may: widgets.length > 0 && !GameService.playing && !WidgetLayoutService.editMode
    readonly property bool watching: may && WindowMatch.overFull && full !== null
    readonly property bool steady: may && !watching && guest !== null
    readonly property var under: watching ? full : steady ? guest : null
    property var last: null                       // the same, also while they fade away from it
    onUnderChanged: if (under) last = under
    property bool open: false                     // the surface is there
    property bool out: false                      // and the widgets are to be seen
    property bool held: false                     // the pointer has hold of them
    property bool aside: false                    // they let the pointer through
    property var layer: null
    // an open panel of the bar's shares their layer, and the ones above it can be seen through: they make way for it
    readonly property bool yielding: Ui.notificationsOpen || Object.values(Ui.cornerPanels).some(p => p.screen === outputName && (layer?.boxes ?? []).some(b => b.x < p.x2 && b.x + b.w > p.x1))

    UsersDemand { service: WindowRoom; active: WindowMatch.overFull && root.widgets.length > 0 }      // it hears of full screen that way

    onWatchingChanged: { if (watching) ahead.restart(); else ahead.stop(); _turn() }
    onSteadyChanged: _turn()
    Component.onCompleted: _turn()
    Component.onDestruction: { _ask(false); WindowMatch.cover(outputName, []); WindowMatch.hide(outputName) }
    function _turn() {
        held = false; aside = false; push.stop(); gone.stop()
        if (!watching) WindowMatch.hide(outputName)
        if (steady) { if (ready) reveal(); else late.restart() } else { late.stop(); leave() }
    }
    function reveal() { late.stop(); close.stop(); open = true; out = true }
    function leave() { out = false; held = false; if (open) close.restart() }
    // over a window alone they wait for its colours, but not for long
    readonly property bool ready: WindowMatch.ready(outputName)
    onReadyChanged: if (ready && steady) reveal()
    Timer { id: late; interval: 900; onTriggered: if (root.steady) root.reveal() }
    Timer { id: close; interval: Math.max(1, Theme.animMs(240)); onTriggered: if (!root.out) { root.open = false; if (root.watching) { if (WindowMatch.on) WindowMatch.refresh(); else WindowMatch.hide(root.outputName) } } }
    // a full-screen window lends its colours before anyone asks, so nothing has to wait for them
    Timer { id: ahead; interval: 500; onTriggered: if (root.watching && WindowMatch.on) WindowMatch.show(root.outputName, root._place(root.full)) }
    function _place(w) { return { address: w.address, title: w.title || "", x: w.at[0], y: w.at[1], w: w.size[0], h: w.size[1], over: true } }

    // ── the pointer ── asked for only while it matters (FrameSense)
    readonly property bool asks: watching || steady && (aside || held)
    property bool _asks: false
    function _ask(on) { if (on === _asks) return; _asks = on; FrameSense.edgers += on ? 1 : -1 }
    onAsksChanged: _ask(asks)
    Connections { target: FrameSense; enabled: root.asks; function onPointerChanged() { root.follow() } }
    function follow() {
        const g = FrameSense.pointer
        if (!asks || !g) return
        const at = g.x >= screen.x && g.x < screen.x + screen.width && g.y >= screen.y && g.y < screen.y + screen.height ? { x: g.x - screen.x, y: g.y - screen.y } : null
        const pushed = Fill.pushed(at, screen.width, screen.height, edges), near = at !== null && Fill.stays(at, screen.width, screen.height, edges, layer?.boxes ?? [])
        if (!held) {
            if (!pushed) push.stop(); else if (!push.running) push.start()
            if (aside && !near) aside = false
        } else if (near) gone.stop()
        else if (!gone.running) gone.start()
    }
    Timer { id: push; interval: 110; onTriggered: root.hold() }
    Timer { id: gone; interval: 600; onTriggered: { root.held = false; if (root.watching) root.leave() } }
    function hold() {
        held = true; aside = false
        if (watching) WindowMatch.show(outputName, _place(full))
        reveal()
    }

    LazyLoader {
        active: root.under !== null || root.open
        PanelWindow {
            id: win
            readonly property var boxes: panels.boxes
            // the widgets and the air they melt into
            readonly property rect area: {
                const W = root.screen.width, H = root.screen.height, a = [W, H, 0, 0]
                for (const b of boxes) { a[0] = Math.min(a[0], b.x); a[1] = Math.min(a[1], b.y); a[2] = Math.max(a[2], b.x + b.w); a[3] = Math.max(a[3], b.y + b.h) }
                if (a[2] <= a[0]) return Qt.rect(0, 0, 1, 1)
                const x = Math.max(0, Math.floor(a[0] - 64)), y = Math.max(0, Math.floor(a[1] - 64))
                return Qt.rect(x, y, Math.min(W, Math.ceil(a[2] + 64)) - x, Math.min(H, Math.ceil(a[3] + 64)) - y)
            }
            screen: root.screen
            visible: root.open && boxes.length > 0
            anchors { top: true; left: true }
            margins { left: win.area.x; top: win.area.y }
            implicitWidth: area.width; implicitHeight: area.height
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "chameleon-frame-over"
            WlrLayershell.layer: contour.bare ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { regions: root.aside || root.yielding || !root.out ? [] : panels.regions }
            Component.onCompleted: root.layer = win
            Component.onDestruction: { root.layer = null; WindowMatch.cover(root.outputName, []) }
            // the reader of that window's colours leaves them out
            readonly property var coverRects: visible ? boxes.map(b => [Math.round(root.screen.x + b.x - 40), Math.round(root.screen.y + b.y - 40), Math.round(b.w + 80), Math.round(b.h + 80)]) : []
            onCoverRectsChanged: WindowMatch.cover(root.outputName, coverRects)

            BezelContour { id: contour; bare: (root.last?.fullscreen ?? 0) >= 2; width: root.screen.width; height: root.screen.height; outputName: root.outputName }
            Item {
                anchors.fill: parent
                visible: root.open
                opacity: !root.out || root.yielding ? 0 : root.aside ? 0.08 : 1
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
                HoverHandler { onHoveredChanged: if (hovered && root.steady && !root.held) root.aside = true }
                Item {      // the soft patches end where the frame and the bars begin: over a bar they would dim what it says
                    x: contour.x0 - win.area.x; y: contour.y0 - win.area.y; width: contour.x1 - contour.x0; height: contour.y1 - contour.y0
                    clip: true
                    Repeater {
                        model: win.boxes
                        RectangularShadow {
                            required property var modelData
                            x: modelData.x - contour.x0 - 22; y: modelData.y - contour.y0 - 22
                            width: modelData.w + 44; height: modelData.h + 44
                            radius: Theme.corner(40); blur: 44; cached: true
                            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, WindowMatch.read?.busy ? 0.8 : 0.93)
                        }
                    }
                }
                FramePanels {
                    id: panels
                    x: -win.area.x; y: -win.area.y
                    width: root.screen.width; height: root.screen.height
                    over: true; guest: root.last
                    screen: root.screen; outputName: root.outputName; outline: contour; ground: Theme.base
                    shift: Qt.point(win.area.x, win.area.y)
                }
            }
        }
    }
}
