import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import "NotifTarget.js" as T

// NotifJump — after a click on a notification: go to the sender's window, or start the app when it has none.
// Apps only ask for attention on their own (Hyprland marks the window urgent), so the shell moves the focus.
Item {
    id: root
    property var job: null               // { note, asked, none }

    signal jumped()                      // somewhere was gone to: lists and panels can close

    // asked: the sender got its own action, so it may open or pick a window itself. none(): nothing to go to
    function go(note, asked, none) {
        if (!note) return
        if (!job) Hypr.windowUsers += 1
        job = { note: note, asked: asked === true, none: none || null }
        settle.stop()
        Hypr.refreshWindows()
        limit.restart()
    }
    function finish() {
        if (!job) return
        limit.stop(); settle.stop()
        job = null
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)
    }
    function found() {
        const entry = T.entryFor(AppCatalog.entries, job.note)
        return { entry: entry, wins: T.windows(Hypr.clients, job.note, entry) }
    }
    function decide() {
        if (!job || settle.running) return
        limit.stop()
        const f = found()
        if (f.wins.length > 1 && job.asked) { settle.restart(); return }   // the sender may name one of its windows
        if (f.wins.length) Hypr.focusWindow(f.wins[0].address)
        else if (!job.asked && f.entry) AppCatalog.launch(f.entry.id)
        const none = !f.wins.length && !job.asked && !f.entry, then = job.none
        finish()
        if (!none) jumped()
        else if (then) then()
    }
    Timer {
        id: settle
        interval: 350
        onTriggered: {
            if (!root.job) return
            const wins = root.found().wins, on = String((Hypr.activeWindow || {}).address || "")
            if (wins.length && !wins.some(w => w.address === on)) Hypr.focusWindow(wins[0].address)
            root.finish(); root.jumped()
        }
    }
    Timer { id: limit; interval: 1500; onTriggered: root.decide() }      // Hyprland did not answer: go by what is known
    Connections {
        target: root.job ? Hypr : null
        function onWindowsUpdated() { root.decide() }
    }
    Connections {
        target: root.job && settle.running ? Hyprland : null
        function onRawEvent(e) {
            if (e.name !== "urgent") return
            const addr = "0x" + String(e.data).replace(/^0x/, "")
            if (root.found().wins.some(w => w.address === addr)) { Hypr.focusWindow(addr); root.finish(); root.jumped() }
        }
    }
}
