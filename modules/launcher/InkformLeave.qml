import QtQuick
import Quickshell.Hyprland
import qs.services

// InkformLeave — how the Inkform launcher goes away when it has drawn words off the screen (InkformPull). Closed, it gives them
// back: they fly out of the ring to where they were taken from. When an app is started they circle in the ring until its window
// is there, then pour into it. The launcher takes no input meanwhile, and without any words it is gone at once.
Item {
    id: root
    property bool open: false
    property bool able: false                  // there are words to give back (InkformPull.allowed)
    property var screen: null                  // the launcher's
    property point origin: Qt.point(0, 0)      // where the launcher starts on it
    property var frozen: null                  // the screen it leaves from
    property bool armed: false                 // set while open, so that the window never blinks as it closes
    property bool launching: false             // an app was started
    readonly property bool on: !open && armed
    property real back: 0                      // 0..1: the way home
    property real hold: 0                      // 0..1: gathered in the ring
    property real pour: 0                      // 0..1: into the new window
    property real dry: 0                       // 0..1: no window came
    property rect goal: Qt.rect(0, 0, 0, 0)    // that window, in the launcher
    property string born: ""                   // its address, until its place is known
    readonly property bool circling: on && launching
    // the words and the scrim of the launcher itself: gone in the first part of the way home; the imprint takes them on a launch
    readonly property real cover: !on ? 1 : launching ? 0 : 1 - Math.min(1, back / 0.28)
    visible: false
    Accessible.ignored: true

    onAbleChanged: if (open) armed = able
    onOpenChanged: {
        if (open) { reset(); armed = able; return }
        if (!armed) return
        frozen = screen
        if (launching) { gather.restart(); patience.restart() }
        else home.restart()
    }
    function reset() {
        home.stop(); gather.stop(); flow.stop(); patience.stop(); fade.stop()
        back = 0; hold = 0; pour = 0; dry = 0; born = ""; launching = false; frozen = null; armed = false; watch(false)
    }
    // called just before the launcher closes on an app
    function launch() { if (open && armed) { launching = true; watch(true) } }

    // a window's place inside the launcher, or null when it is not on this screen
    function placeOf(c) {
        const m = Hyprland.monitorFor(root.frozen || root.screen)
        if (!m || !c || c.monitor !== m.id || c.workspace?.id !== m.activeWorkspace?.id || !(c.size?.[0] > 40) || !(c.size?.[1] > 40)) return null
        return Qt.rect(c.at[0] - m.x - root.origin.x, c.at[1] - m.y - root.origin.y, c.size[0], c.size[1])
    }
    property bool watching: false
    function watch(yes) {
        if (yes === watching) return
        watching = yes
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (yes ? 1 : -1))
    }
    Component.onDestruction: watch(false)
    Connections {
        target: Hyprland
        enabled: root.watching && root.born === ""
        function onRawEvent(e) { if (e.name === "openwindow") root.born = "0x" + String(e.data).split(",")[0].replace(/^0x/, "") }
    }
    Connections {
        target: Hypr
        enabled: root.watching && root.born !== "" && !flow.running
        function onWindowsUpdated() {
            const c = (Hypr.clients || []).find(w => w.address === root.born)
            if (!c) return
            const at = root.placeOf(c)
            if (!at) { root.born = ""; return }
            root.goal = at; patience.stop(); flow.restart()
        }
    }
    NumberAnimation { id: home; target: root; property: "back"; from: 0; to: 1; duration: Theme.animMs(780); onFinished: root.reset() }
    NumberAnimation { id: gather; target: root; property: "hold"; from: 0; to: 1; duration: Theme.animMs(260); easing.type: Easing.OutCubic }
    NumberAnimation { id: flow; target: root; property: "pour"; from: 0; to: 1; duration: Theme.animMs(680); onFinished: root.reset() }
    // no window came (it runs in a terminal's tab, or takes its time): the ink dries up
    Timer { id: patience; interval: 2200; onTriggered: fade.restart() }
    NumberAnimation { id: fade; target: root; property: "dry"; from: 0; to: 1; duration: Theme.animMs(320); onFinished: root.reset() }
}
