pragma Singleton
import QtQuick
import Quickshell
import qs.services
import "Visuals.js" as V

// VisualsState — the visualiser screen (VisualsWindow): whether it is open, on which screen, out of which circle it came,
// and its settings (layout.visuals). Its window lives until it has closed again.
Singleton {
    id: root
    property bool open: false
    property bool wanted: false
    property string screenName: ""
    property var from: null                       // { x, y, r } on that screen: the player's cover. null: the middle
    readonly property var cfg: ShellState.layout.visuals || {}
    readonly property string look: V.step(V.look(root.cfg.look).id, 0, InkLevel.off)
    // the real MilkDrop presets instead (Milkdrop.qml), when they are there and their program runs
    readonly property bool real: root.cfg.look === "milkdrop" && Milkdrop.there && root.strikes < 3
    property int strikes: 0                      // how often that program went down since the screen opened
    readonly property bool auto: root.cfg.auto !== false
    readonly property int every: Math.max(10, Number(root.cfg.every) || 25)
    // false: the wallpaper's colours, for MilkDrop presets too
    readonly property bool all: root.cfg.colours === "all"
    readonly property bool calm: root.cfg.calm === true
    function put(key, value) { ShellState.set("layout", "visuals." + key, value) }

    function openFrom(name, circle) {
        if (root.wanted) return
        root.screenName = String(name || "")
        root.from = circle
        root.strikes = 0
        Milkdrop.users++
        root.wanted = true
        root.open = true
    }
    function toggle(name) { if (root.wanted) root.close(); else root.openFrom(name, null) }
    function close() { root.open = false }
    function gone() { if (!root.open && root.wanted) { root.wanted = false; Milkdrop.users-- } }
}
