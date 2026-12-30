pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "frame/FrameFx.js" as Fx

// FrameSense — where the pointer and a floating window are, for the screen frame that reaches for them (components/FrameFx.qml),
// and where the focused window is, for the widgets that make room for it (WindowRoom).
// Hyprland sends no event for either, so its own socket is asked (no program is started): often while one of them is near the
// screen's edge, seldom away from it, and not at all without a user.
Singleton {
    id: root
    property int users: 0
    property int edgers: 0                        // of the pointer over a window with widgets on it (modules/widgets/frame/FrameOver.qml)
    property int watchers: 0                      // of the focused window alone: asked less often
    property int lights: 0                        // of the pointer alone, anywhere on the screen (services/ShadowLight.qml)
    property var pointer: null                    // { x, y }, in Hyprland's global layout
    property var floating: null                   // the focused window while it floats: { x, y, w, h }
    property var front: null                      // the focused window, for watchers: { address, x, y, w, h, floating }
    readonly property bool covered: !!Hypr.activeWindow?.fullscreen      // a full-screen window covers the frame
    readonly property bool asking: path !== "" && (covered ? edgers > 0 : users + watchers + lights > 0)
    readonly property string path: String(Hyprland.requestSocketPath || "")
    readonly property bool floats: Hypr.activeWindow?.floating === true
    property int _calm: 0                         // answers in a row that changed nothing
    property bool _near: false

    onEdgersChanged: if (edgers > 0 && users + lights === 0) pointer = null      // it was not kept up to date until now

    // Hypr reads the windows only for someone who needs them
    property bool _fed: false
    function _feed(on) { if (on === _fed) return; _fed = on; Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (on ? 1 : -1)); if (on) Hypr.refreshWindows() }
    onUsersChanged: _feed(users > 0)

    onAskingChanged: if (!asking) { sock.connected = false; pointer = null; floating = null; front = null; _calm = 0 }

    function read(text) {
        const at = text.match(/^\s*(-?\d+), *(-?\d+)/)
        if (!at) return
        const p = { x: Number(at[1]), y: Number(at[2]) }, brace = text.indexOf("{")
        if (brace < 0 && sock.whole) return      // the window comes after the pointer
        let w = null, f = null
        if (brace >= 0) try {
            const o = JSON.parse(text.slice(brace))
            if (o.at && o.size && !o.fullscreen) f = { address: o.address, x: o.at[0], y: o.at[1], w: o.size[0], h: o.size[1], floating: o.floating === true }
            if (o.floating && !o.fullscreen && o.at && o.size) w = { x: o.at[0], y: o.at[1], w: o.size[0], h: o.size[1] }
        } catch (e) { return }                   // the rest of the answer is still on its way
        sock.connected = false                   // the answer is whole. Left to Hyprland, every closed line is a warning in the log
        const moved = JSON.stringify(f) !== JSON.stringify(front)
        if (moved) front = f
        const same = !moved && pointer && (users + edgers + lights === 0 || p.x === pointer.x && p.y === pointer.y) && JSON.stringify(w) === JSON.stringify(floating)
        _calm = same ? _calm + 1 : 0
        if (same) return
        pointer = p; floating = w
        const s = Quickshell.screens.find(q => p.x >= q.x && p.x < q.x + q.width && p.y >= q.y && p.y < q.y + q.height)
        const box = s ? [s.x, s.y, s.x + s.width, s.y + s.height] : null
        const side = box && w ? Fx.windowPoint(box, w) : null
        _near = !!box && (Fx.nearest(box, p.x, p.y).off < 300 || !!side && Fx.nearest(box, side.x, side.y).off < 220)
    }

    Timer {
        interval: !root.covered && root.lights > 0 ? (root._calm > 40 ? 200 : 33) : root.covered ? (root._calm > 12 ? 160 : 60) : root._calm > (root.users > 0 ? 60 : 8) ? (root.users > 0 ? 250 : 400) : root._near && root.users > 0 ? 33 : 110
        running: root.asking
        repeat: true
        onTriggered: { sock.connected = false; sock.got = ""; sock.connected = true }
    }
    Socket {
        id: sock
        property string got: ""
        property bool whole: false                // the focused window was asked for as well
        path: root.path
        parser: SplitParser { splitMarker: ""; onRead: data => { sock.got += data; root.read(sock.got) } }
        onConnectedChanged: if (connected) { whole = !root.covered && (root.floats || root.watchers > 0); write(whole ? "[[BATCH]]cursorpos;j/activewindow" : "cursorpos"); flush() }
        onError: {}
    }
}
