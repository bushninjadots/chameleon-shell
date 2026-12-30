pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "shadow/ShadowLight.js" as SLi

// ShadowLight — the light the desktop widgets' shadows fall away from (layout.shadows.light: above, the mouse, or the time of day),
// the holes the mouse leaves in them, and the beat of the music (modules/widgets/WidgetShadows.qml, WidgetFrame.qml).
// It moves only while the mouse does, and rests with less motion on, over a full-screen window and without widgets.
Singleton {
    id: root
    property int users: 0                         // displays that draw widget shadows
    readonly property var cfg: Shadows.cfg
    readonly property bool calm: Theme.reducedMotion || ShellState.safeMode
    readonly property bool sensed: String(Hyprland.requestSocketPath || "") !== ""     // only Hyprland can say where the mouse is
    readonly property string light: { const l = SLi.light(cfg.light); return l === "mouse" && (calm || !sensed) ? "above" : l }
    readonly property bool follows: light === "mouse"
    readonly property bool parts: cfg.part !== false && !InkLevel.plain && !calm && sensed
    readonly property bool rises: cfg.rise !== false && !calm
    readonly property bool dances: cfg.music !== false && !InkLevel.plain && !calm
    readonly property bool wanted: users > 0 && (follows || parts)

    // where it stands, gliding after the mouse; false until the mouse was seen once
    property bool here: false
    property real x: 0
    property real y: 0
    property var holes: []
    property real drift: 0                        // moves the smoke at the edges of the holes, only while the mouse does
    property real beat: 0
    readonly property matrix4x4 holesA: Qt.matrix4x4(...SLi.packed(holes, 0))
    readonly property matrix4x4 holesB: Qt.matrix4x4(...SLi.packed(holes, 4))
    readonly property real open: parts && holes.length > 0 ? 1 : 0

    property bool _asked: false
    onWantedChanged: { if (wanted !== _asked) { _asked = wanted; FrameSense.lights += wanted ? 1 : -1 } if (!wanted) { here = false; holes = [] } }
    onPartsChanged: if (!parts) holes = []
    readonly property var pointer: wanted ? FrameSense.pointer : null
    onPointerChanged: {
        if (!pointer) return
        if (!here) { here = true; x = pointer.x; y = pointer.y }
        else glide.running = true
    }
    FrameAnimation {
        id: glide
        running: false
        onTriggered: {
            const p = root.pointer
            if (!p) { running = false; return }
            const dt = Math.min(0.05, frameTime), k = 1 - Math.exp(-dt * 14), dx = p.x - root.x, dy = p.y - root.y, there = Math.abs(dx) + Math.abs(dy) < 0.5
            root.x = there ? p.x : root.x + dx * k; root.y = there ? p.y : root.y + dy * k
            if (root.parts) { root.holes = SLi.part(root.holes, root.x, root.y, dt); root.drift = (root.drift + dt) % 600 }
            if (there && (!root.parts || SLi.closed(root.holes))) running = false
        }
    }

    // the hour, in quarters: often enough for a shadow, seldom enough for the windows, whose shadow Hyprland is told
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.light === "day" }
    readonly property real hour: clock.hours + Math.floor(clock.minutes / 15) / 4
    readonly property var sun: light === "day" ? SLi.sun(hour) : null

    // where the shadow of a widget with its middle at cx, cy falls; null: straight down, as its look says
    function fallAt(cx, cy) { return sun ? sun : follows && here ? SLi.away(x, y, cx, cy) : null }

    readonly property string mood: SLi.mood(cfg)
    function setMood(name) { const m = SLi.MOODS[name]; if (m) for (const k in m) Shadows.set(k, m[k]) }
}
