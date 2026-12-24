pragma Singleton
import QtQuick
import Quickshell

// InkFlight — pictures on their way across a screen as ink: a screenshot to its preview, a file into the Stash and out again.
// fly({...}) asks for one; modules/inkfx/InkFlightHost draws it on a click-through layer over that screen. Coordinates are the
// screen's own. `done` runs exactly once, also when nothing can fly (reduced motion, no ink, no graphics card, no such screen), so a
// caller may hide the real thing until then.
//   screen: name    from, to: rect    ms    face: what modules/stash/StashFace shows, a Stash entry or Placement.fileFace(path)
//   both boxes shrink to the picture's shape
//   fall: run down and vanish instead of going to `to`    back: play it backwards    wait: ms before it leaves
//   startA, endA: opacity it leaves and lands with    fault: amber    hole: dim the place it leaves    radFrom, radTo: corners
Singleton {
    id: root
    property var flights: []
    property bool plain: false          // the host found no graphics card: nothing flies from now on
    readonly property bool able: !InkLevel.plain && !ContextProfile.suspendOverlays && !root.plain
    property int _next: 1

    function _good(r) { return !!r && r.width >= 1 && r.height >= 1 && [r.x, r.y, r.width, r.height].every(Number.isFinite) }
    function fly(o) {
        const done = o.done || (() => {})
        const to = o.fall ? o.from : o.to
        const scr = Quickshell.screens.find(s => s.name === o.screen)
        if (!root.able || !scr || !root._good(o.from) || !root._good(to)) { done(); return 0 }
        const f = Object.assign({ fall: false, back: false, wait: 0, ms: 500, startA: 1, endA: 1, fault: false, hole: false, radFrom: 0, radTo: 0 },
                                o, { id: root._next++, to: to, done: done, born: Date.now() })
        root.flights = root.flights.concat([f])
        return f.id
    }
    function finish(id) {
        const f = root.flights.find(v => v.id === id)
        if (!f) return
        root.flights = root.flights.filter(v => v !== f)
        f.done()
    }
    // everything lands at once (a new screenshot must not have ink in it)
    function clear() {
        const all = root.flights
        root.flights = []
        all.forEach(f => f.done())
    }
    onAbleChanged: if (!root.able) root.clear()

    // a screen that went away, or a picture that never loaded, must not keep the real thing hidden
    Timer {
        interval: 500; repeat: true
        running: root.flights.length > 0
        onTriggered: {
            const now = Date.now()
            root.flights.filter(f => now - f.born > f.wait + f.ms * 2 + 1500).forEach(f => root.finish(f.id))
        }
    }
}
