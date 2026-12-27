import QtQuick
import Quickshell.Hyprland
import qs.services

// BorderLight — master-spec §2.1: the active Hyprland border mirrors the desktop light. With geometry.hyprBorder
// .followLight on and a colour role on the active border (not AUTO / NONE), the gradient's lit end faces the
// screen centre, where the light rests between windows. The angle is rounded to 15° and sent live, never
// persisted, only when the focused window or its place changes; turning it off restores the saved border.
// Angle: Hyprland's gradient angle, 0° = left to right, counter-clockwise positive (y up), as in CSS-less maths.
QtObject {
    id: bl
    required property var hypr

    readonly property var hb: (ShellState.geometry || {}).hyprBorder || {}
    readonly property bool on: hb.followLight === true && !!hb.active && hb.active !== "auto" && hb.active !== "none"
    readonly property int angle: {
        const w = bl.hypr.activeWindow
        if (!bl.on || !w || !Array.isArray(w.at) || !Array.isArray(w.size)) return -1
        const m = Hyprland.monitors.values.find(mm => mm.id === w.monitor)
        if (!m) return -1
        const dx = (m.x + m.width / 2) - (w.at[0] + w.size[0] / 2)
        const dy = (m.y + m.height / 2) - (w.at[1] + w.size[1] / 2)
        if (Math.abs(dx) < 1 && Math.abs(dy) < 1) return 270            // centred: light from above
        // the gradient runs from the lit colour toward the dim one, so it points away from the light
        const deg = Math.atan2(dy, -dx) * 180 / Math.PI                   // screen y is down: flip for maths angles
        return ((Math.round(deg / 15) * 15) % 360 + 360) % 360
    }
    property int _sent: -1
    property bool _held: false

    function push() {
        if (!bl.on || bl.angle < 0 || bl.angle === bl._sent || Theme.look || home.running) return      // never in a window's colours (WindowMatch)
        const lit = Theme.namedColor(bl.hb.active, Theme.signal)
        bl._sent = bl.angle
        bl.hypr.setOptions({ "general:col:active_border": bl.hypr.borderGradient([bl.hypr.colorRgba(lit, 0.93), bl.hypr.colorRgba(Theme.hairline, 0.55)], bl.angle) })
    }
    onAngleChanged: push()
    property Connections back: Connections { target: Theme; enabled: bl.on; function onLookChanged() { if (!Theme.look) home.restart() } }
    property Timer home: Timer { id: home; interval: Theme.animMs(900) + 50; onTriggered: bl.push() }      // the colours have glided back
    onOnChanged: {
        if (on && !_held) { bl.hypr.windowUsers++; _held = true; bl.hypr.refreshWindows() }
        else if (!on && _held) { bl.hypr.windowUsers = Math.max(0, bl.hypr.windowUsers - 1); _held = false; _sent = -1; bl.hypr.refreshRuntime() }
        push()
    }
    Component.onCompleted: if (on) { bl.hypr.windowUsers++; _held = true; push() }
    Component.onDestruction: if (_held) bl.hypr.windowUsers = Math.max(0, bl.hypr.windowUsers - 1)
}
