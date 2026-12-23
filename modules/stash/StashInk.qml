import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "StashPlacement.js" as Placement

// StashInk — what the Stash looks like in motion (services/InkFlight): a drop gathers from the pointer into its tile, or into the
// bar's button while the drawer is shut; opening pours the tiles out of the button and closing pours them back; a removed tile
// runs down and Undo brings it up again; a refused drop falls in amber. StashService works the same without any of it.
Scope {
    id: root
    readonly property int most: 9           // tiles in motion at once: the rows the drawer shows
    property var _later: []
    property var _drag: null

    // a window that just appeared has its size, and lies under the ink, a moment later
    function later(job) { root._later = root._later.concat([job]); soon.start() }
    Timer {
        id: soon
        interval: 50
        onTriggered: { const jobs = root._later; root._later = []; jobs.forEach(job => job()) }
    }

    function button(screenName) {
        const m = StashService.buttonOn(screenName)
        if (!m) return null
        const p = m.mapToItem(m.bar.contentItem, 0, 0)
        return Qt.rect(m.bar.screenOriginX + p.x, m.bar.screenOriginY + p.y, m.width, m.height)
    }
    function tile(id) { return StashService.drawer ? StashService.drawer.rectFor(id) : null }
    function around(o, w, h) { return Qt.rect(o.x - w / 2, o.y - h / 2, w, h) }
    function drawerOn(screenName) { return !!StashService.drawer && StashService.drawer.screenName === screenName }

    function arrive(ids, origin) {
        const inDrawer = root.drawerOn(origin.screen)
        let flew = false
        ids.forEach((id, i) => {
            const item = StashService.items.find(v => v.id === id)
            const to = inDrawer ? root.tile(id) : root.button(origin.screen)
            if (!item || !to || i >= root.most || !InkFlight.able) { StashService.landed(id); return }
            flew = true
            InkFlight.fly({ screen: origin.screen, from: origin.rect || root.around(origin, 190, 130), to: to, face: item, ms: inDrawer ? 500 : 420,
                            wait: i * 35, startA: origin.rect ? 1 : 0, endA: inDrawer ? 1 : 0, radTo: Theme.corner(6), done: () => StashService.landed(id) })
        })
        if (origin.left) origin.left(flew)
    }
    function top() { return StashService.items.slice(0, root.most).map(v => v.id) }
    // `ids` as they were when they were held: the list may have changed since
    function pour(ids, out) {
        const drawer = StashService.drawer, from = drawer ? root.button(drawer.screenName) : null
        ids.forEach((id, i) => {
            const item = StashService.items.find(v => v.id === id), at = drawer ? drawer.rectFor(id) : null
            if (!from || !item || !at) { StashService.landed(id); return }
            InkFlight.fly({ screen: drawer.screenName, from: out ? from : at, to: out ? at : from, face: item, ms: 430, wait: i * (out ? 35 : 20),
                            startA: out ? 0 : 1, endA: out ? 1 : 0, radFrom: Theme.corner(6), radTo: Theme.corner(6), done: () => StashService.landed(id) })
        })
    }

    Connections {
        target: StashService
        function onArrived(ids, origin) { root.later(() => root.arrive(ids, origin)) }
        function onRefused(entry, origin) {
            if (!origin.rect) InkFlight.fly({ screen: origin.screen, from: root.around(origin, 92, 62), face: entry, fall: true, fault: true, ms: 620, radFrom: Theme.corner(6) })
        }
        function onOpenedChanged() {
            if (!StashService.opened || !InkFlight.able) return
            const ids = root.top()
            StashService.hold(ids)
            root.later(() => root.pour(ids, true))
        }
        function onClosing() { InkFlight.clear(); if (InkFlight.able) root.pour(root.top(), false) }
        function onRemoving(item) {
            const at = root.tile(item.id)
            if (at) InkFlight.fly({ screen: StashService.drawer.screenName, from: at, face: item, fall: true, ms: 620, radFrom: Theme.corner(6) })
        }
        function onRestored(item) {
            if (!InkFlight.able || !StashService.drawer) return
            StashService.hold([item.id])
            root.later(() => {
                const at = root.tile(item.id)
                if (!at) { StashService.landed(item.id); return }
                InkFlight.fly({ screen: StashService.drawer.screenName, from: at, face: item, fall: true, back: true, ms: 560, radFrom: Theme.corner(6), done: () => StashService.landed(item.id) })
            })
        }
        function onDraggedOut(item, accepted) {
            if (!InkFlight.able || pointer.running) return
            if (!accepted) StashService.hold([item.id])
            root._drag = { item: item, accepted: accepted }
            pointer.running = true
        }
    }

    // where a drag ended: only the compositor knows
    Process {
        id: pointer
        command: [Quickshell.shellDir + "/tools/hypr-query.sh", "cursor"]
        stdout: StdioCollector { id: spot }
        onExited: {
            const drag = root._drag, m = spot.text.match(/(-?\d+)\s*,\s*(-?\d+)/)
            root._drag = null
            if (!drag) return
            const at = m ? Placement.onScreen((Number(m[1]) - 1) + "," + (Number(m[2]) - 1) + " 2x2", Quickshell.screens) : null
            const to = root.tile(drag.item.id), done = () => StashService.landed(drag.item.id)
            if (!at || (!drag.accepted && !(to && root.drawerOn(at.screen)))) { done(); return }
            if (drag.accepted) InkFlight.fly({ screen: at.screen, from: root.around(at.rect, 190, 130), to: root.around(at.rect, 62, 42), face: drag.item, ms: 460, startA: 0, endA: 0 })
            else InkFlight.fly({ screen: at.screen, from: root.around(at.rect, 92, 62), to: to, face: drag.item, ms: 460, radTo: Theme.corner(6), done: done })
        }
    }
}
