import QtQuick
import qs.services
import qs.components
import "../../../services/frame/AppSuit.js" as Suit
import "../../../services/frame/FrameRoom.js" as FrameRoom

// FrameSuit — the widgets FramePanels shows now: the person's own, or the set that suits the app a display is given to (AppSuit.js).
// Both are listed for as long as one of them moves, so the ones that leave fold into the frame like any other.
QtObject {
    id: suit
    required property var own                     // the person's widgets in this frame
    required property var host                    // Hyprland's window that decides, or null
    required property var opening
    required property var homes                   // where the own ones live: FrameRoom.homes
    required property bool agents                 // some are at work

    readonly property string wish: host ? Suit.setFor(host.class, AppCatalog.entryForClass(host.class), WindowMatch.apps, WindowMatch.suits, { music: MprisService.hasPlayer }) : ""
    readonly property bool work: wish === "work"
    readonly property string edge: Suit.homeEdge(homes)
    readonly property var now: wish === "" ? own : Suit.widgets(wish, own, edge, opening, { agents: agents })
    readonly property string key: JSON.stringify(now.map(w => w.id))
    property var last: []                         // the made ones that were there before, until they are back in the frame
    property var _was: []
    onKeyChanged: {
        last = _was.filter(w => !now.some(n => n.id === w.id))
        _was = now.filter(w => String(w.id).startsWith("suit-"))
        if (last.length) gone.restart()
    }
    property Timer gone: Timer { interval: Theme.animMs(900) + 200; onTriggered: suit.last = [] }
    readonly property var all: now.concat(own.concat(last).filter(w => !now.some(n => n.id === w.id)))
    readonly property var meant: { const m = {}; for (const w of now) m[w.id] = true; return m }
}
