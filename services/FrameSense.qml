pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "frame/FrameFx.js" as Fx

// FrameSense — where the pointer and a floating window are, for the screen frame that reaches for them (components/FrameFx.qml).
// Hyprland sends no event for either, so its own socket is asked (no program is started): often while one of them is near the
// screen's edge, seldom away from it, and not at all without a user.
Singleton {
    id: root
    property int users: 0
    property var pointer: null                    // { x, y }, in Hyprland's global layout
    property var floating: null                   // the focused window while it floats: { x, y, w, h }
    readonly property bool asking: users > 0 && path !== "" && !Hypr.activeWindow?.fullscreen      // a full-screen window covers the frame
    readonly property string path: String(Hyprland.requestSocketPath || "")
    readonly property bool floats: Hypr.activeWindow?.floating === true
    property int _calm: 0                         // answers in a row that changed nothing
    property bool _near: false

    // Hypr reads the windows only for someone who needs them
    property bool _fed: false
    function _feed(on) { if (on === _fed) return; _fed = on; Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (on ? 1 : -1)); if (on) Hypr.refreshWindows() }
    onUsersChanged: _feed(users > 0)

    onAskingChanged: if (!asking) { sock.connected = false; pointer = null; floating = null; _calm = 0 }

    function read(text) {
        const at = text.match(/^\s*(-?\d+), *(-?\d+)/)
        if (!at) return
        const p = { x: Number(at[1]), y: Number(at[2]) }, brace = text.indexOf("{")
        let w = null
        if (brace >= 0) try {
            const o = JSON.parse(text.slice(brace))
            if (o.floating && !o.fullscreen && o.at && o.size) w = { x: o.at[0], y: o.at[1], w: o.size[0], h: o.size[1] }
        } catch (e) { return }                   // the rest of the answer is still on its way
        const same = pointer && p.x === pointer.x && p.y === pointer.y && JSON.stringify(w) === JSON.stringify(floating)
        _calm = same ? _calm + 1 : 0
        if (same) return
        pointer = p; floating = w
        const s = Quickshell.screens.find(q => p.x >= q.x && p.x < q.x + q.width && p.y >= q.y && p.y < q.y + q.height)
        const box = s ? [s.x, s.y, s.x + s.width, s.y + s.height] : null
        const side = box && w ? Fx.windowPoint(box, w) : null
        _near = !!box && (Fx.nearest(box, p.x, p.y).off < 300 || !!side && Fx.nearest(box, side.x, side.y).off < 220)
    }

    Timer {
        interval: root._calm > 60 ? 250 : root._near ? 33 : 110
        running: root.asking
        repeat: true
        onTriggered: { sock.connected = false; sock.got = ""; sock.connected = true }
    }
    Socket {
        id: sock
        property string got: ""
        path: root.path
        parser: SplitParser { splitMarker: ""; onRead: data => { sock.got += data; root.read(sock.got) } }
        onConnectedChanged: if (connected) { write(root.floats ? "[[BATCH]]cursorpos;j/activewindow" : "cursorpos"); flush() }
        onError: {}
    }
}
