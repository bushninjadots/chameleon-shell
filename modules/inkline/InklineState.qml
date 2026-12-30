pragma Singleton
import QtQuick
import Quickshell
import qs.services

// InklineState — what every bar's ink line shares: the settings (layout.inkline), where each screen's bar is so the search
// can open from it, and the level the line shows in place of the small volume / brightness window (Osd).
Singleton {
    id: root
    readonly property var cfg: ShellState.layout.inkline || {}
    readonly property bool on: root.cfg.enabled === true && !InkLevel.off
    readonly property bool show: root.cfg.show !== false      // the line itself; without it the pictures, the news and the search stay
    readonly property string line: ["song", "day", "none"].indexOf(root.cfg.line) >= 0 ? root.cfg.line : "song"
    readonly property bool sound: root.cfg.sound !== false
    readonly property bool news: root.cfg.news !== false
    readonly property bool pictures: root.cfg.pictures !== false
    readonly property bool search: root.on && root.cfg.search !== "own"

    // output name -> { edge, y, x0, x1, mid }: the edge of its bar that the search hangs from
    property var docks: ({})
    function setDock(output, d) {
        if (!output || JSON.stringify(root.docks[output]) === JSON.stringify(d || undefined)) return
        const n = Object.assign({}, root.docks)
        if (d) n[output] = d; else delete n[output]
        root.docks = n
    }
    function dockFor(output) { return root.search ? root.docks[output] || null : null }

    property string searchOn: ""                 // the screen whose bar the open search hangs from

    // how many bars can write words now; they take over messages and levels
    property int writers: 0
    signal levelled(string kind, real value, bool muted)
    function takeLevel(kind, value, muted) {
        const k = ({ VOL: "volume", LUM: "brightness" })[kind]
        if (!k || root.writers <= 0) return false
        root.levelled(k, value, muted === true)
        return true
    }
    // the power page's hold, 0..1, which its picture draws
    property real holding: 0
}
