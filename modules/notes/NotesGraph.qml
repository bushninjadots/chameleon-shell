pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../inkwell"
import "../../services/notes/NotesForce.js" as F

// NotesGraph — the notes as dots, a to-do as a ring, each place on its own ground; a line joins what is joined, a dotted one is a guess
// (NotesBook.web). A click on a dot opens it, on a dotted line keeps it, on a line cuts it, on a place's name shows only that place.
// Dragging from a dot to another joins them, to a place's name moves it there, to an empty spot makes a new note joined to it. Dragging
// the ground and the wheel move the view. Every colour is the theme's. Where the dots lie is NotesForce's; `clock` runs only while
// something moves, a graph at rest draws nothing.
Item {
    id: graph
    required property var book
    property string openId: ""
    property bool full: false                    // it has the whole page
    property bool live: true                     // on screen
    property color ink: Theme.base
    signal opened(string id)
    signal fullAsked()
    signal closeAsked()
    signal made(string id)                       // a new note, joined to the dragged one
    signal parted(string a, string b)

    readonly property var web: graph.book.web
    readonly property var places: NotesVault.places
    readonly property string sel: graph.book.tab === "vault" && !graph.book.finding && graph.places.some(p => p.id === graph.book.place) ? graph.book.place : ""
    readonly property string query: graph.book.finding ? graph.book.query.trim().toLowerCase() : ""
    readonly property var byId: { const m = {}; graph.web.nodes.forEach(n => m[n.id] = n); return m }
    property var dots: ({})
    property var ground: ({})
    property string built: ""                    // what they were laid out for
    property real heat: 0
    property var cam: ({ x: 0, y: 0, k: 1 })
    property var to: null                        // where the view goes
    property bool follow: true                   // the view keeps what it shows in frame, until it is moved by hand
    property string hot: ""                      // the dot under the pointer
    property string hotPlace: ""
    property var hotLine: null                   // { a, b, guess }
    property var drag: null                      // { id, x, y, over, place } | { id: "", x, y, cam }
    property var run: null                       // ink on its way along a line: { a, b, t }
    property var labels: ({})                    // NotesForce.names
    property var heads: ({})                     // the places' names: { x, y }
    readonly property bool busy: graph.heat > F.REST || graph.to !== null || graph.run !== null
    readonly property bool still: Theme.animMs(100) === 0

    function sx(o) { return (o.x - graph.cam.x) * graph.cam.k + graph.width / 2 }
    function sy(o) { return (o.y - graph.cam.y) * graph.cam.k + graph.height / 2 }
    function radius(n) { return ((n.todo ? 3.6 : 2.8) + Math.sqrt(n.ties) * 1.35) * Math.min(1.5, Math.max(0.8, graph.cam.k)) }

    // ── what there is ──
    function renew() {
        if (!graph.live || graph.width < 60 || graph.height < 60) return
        const had = Object.keys(graph.dots).length ? graph.dots : NotesVault.spots, fresh = Object.keys(graph.dots).length === 0
        const shape = Math.round(graph.width) + "x" + Math.round(graph.height), known = fresh && NotesVault.spotsIn === shape && graph.web.nodes.length > 0 && graph.web.nodes.every(n => had[n.id])
        // another word in a note, but the same dots and lines: nothing moves
        const build = shape + JSON.stringify([graph.places.map(p => p.id), graph.web.nodes.map(n => [n.id, n.place]), graph.web.edges, graph.web.guesses])
        if (!fresh && build === graph.built) { graph.paint(); return }
        graph.built = build
        graph.ground = F.anchors(graph.places, graph.width, graph.height)
        graph.dots = F.place(had, graph.web.nodes, graph.ground, graph.web.near)
        // the first picture is a finished one; later changes can be seen to happen
        graph.heat = fresh || graph.still ? F.settle(graph.dots, graph.web, graph.ground, known ? 0.3 : 1, 300000) : 1
        if (graph.still) graph.heat = 0           // no motion: a very full graph stays as far as it got
        NotesVault.spots = graph.dots; NotesVault.spotsIn = shape
        graph.aim(fresh)
    }
    function aim(now) {
        const ids = graph.web.nodes.filter(n => graph.sel === "" || n.place === graph.sel).map(n => n.id), g = graph.ground[graph.sel || "misc"] ?? { x: 0, y: 0 }
        const t = F.fit(F.box(graph.dots, ids) ?? { l: g.x - 60, t: g.y - 60, r: g.x + 60, b: g.y + 60 }, graph.width, graph.height, graph.full ? 130 : 52, graph.full ? (graph.sel ? 3 : 2.3) : 1.9)
        graph.follow = true
        if (now || graph.still) { graph.cam = t; graph.to = null } else graph.to = t
        graph.paint()
    }
    function ran(a, b) { if (!graph.still && graph.dots[a] && graph.dots[b]) graph.run = { a: a, b: b, t: 0 } }
    onWebChanged: Qt.callLater(graph.renew)
    onPlacesChanged: Qt.callLater(graph.renew)
    onLiveChanged: { if (!graph.live) graph.dots = ({}); Qt.callLater(graph.renew) }
    onFullChanged: { graph.follow = true; Qt.callLater(graph.resized) }
    onWidthChanged: Qt.callLater(graph.resized); onHeightChanged: Qt.callLater(graph.resized)
    onSelChanged: Qt.callLater(graph.aim)
    onQueryChanged: Qt.callLater(graph.paint)
    onOpenIdChanged: Qt.callLater(graph.paint)
    Component.onCompleted: graph.renew()
    function resized() { graph.dots = ({}); graph.renew() }       // another shape: the places lie differently, shown finished

    FrameAnimation {
        id: clock
        running: graph.busy && graph.live && graph.visible
        onTriggered: graph.tick(Math.min(0.05, clock.frameTime))
    }
    function tick(dt) {
        if (graph.heat > F.REST) {
            let h = graph.heat
            for (let i = Math.max(1, Math.min(3, Math.round(dt * 90))); i > 0 && h > F.REST; i--) h = F.step(graph.dots, graph.web, graph.ground, h)
            graph.heat = h
            if (graph.follow && !graph.drag) graph.aim(false)
        }
        if (graph.to) {
            const e = 1 - Math.exp(-dt * 9), c = graph.cam, t = graph.to
            graph.cam = { x: c.x + (t.x - c.x) * e, y: c.y + (t.y - c.y) * e, k: c.k + (t.k - c.k) * e }
            if (Math.abs(t.k - c.k) < 0.002 && Math.hypot(t.x - c.x, t.y - c.y) < 0.2) { graph.cam = t; graph.to = null }
        }
        if (graph.run) graph.run = graph.run.t >= 1 ? null : { a: graph.run.a, b: graph.run.b, t: graph.run.t + dt / 0.95 }
        graph.paint()
    }

    // ── one picture: where everything lies now, and how strong it is ──
    function strength(n, near) {
        if (graph.query !== "") { const it = graph.book.item(n.id); return it && (it.text + " " + it.body).toLowerCase().indexOf(graph.query) >= 0 ? 1 : 0.13 }
        if (near) return near[n.id] ? 1 : 0.22
        return graph.sel === "" || n.place === graph.sel ? 0.92 : 0.2
    }
    function shows(g) { const k = graph.hot || graph.openId, near = graph.web.near; return g[0] === k || g[1] === k || !near[g[0]].length || !near[g[1]].length }        // guesses are for what is still loose
    function paint() {
        const nodes = graph.web.nodes, at = {}, lit = {}, f = graph.drag && graph.drag.id ? graph.drag.id : graph.hot
        if (nodes.length !== dotsRep.count || !nodes.every(n => graph.dots[n.id])) return
        let near = null
        if (f && graph.web.near[f]) {
            near = {}; near[f] = true
            graph.web.near[f].forEach(id => near[id] = true)
            graph.web.guesses.forEach(g => { if (g[0] === f) near[g[1]] = true; else if (g[1] === f) near[g[0]] = true })
        }
        nodes.forEach((n, i) => {
            const o = graph.dots[n.id], d = dotsRep.itemAt(i), s = graph.strength(n, near)
            lit[n.id] = s
            at[n.id] = { x: graph.sx(o), y: graph.sy(o), r: graph.radius(n) }
            d.x = at[n.id].x; d.y = at[n.id].y; d.r = at[n.id].r; d.opacity = s
        })
        const key = f || (graph.sel === "" ? graph.openId : ""), hl = graph.hotLine
        graph.web.edges.forEach((e, i) => {
            const l = linesRep.itemAt(i), a = at[e[0]], b = at[e[1]]
            if (!l) return
            const over = hl !== null && !hl.guess && hl.a === e[0] && hl.b === e[1], own = e[0] === key || e[1] === key
            l.x = a.x; l.y = a.y - l.height / 2; l.width = Math.hypot(b.x - a.x, b.y - a.y); l.rotation = Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI
            l.hot = over || own
            l.height = over ? 2 : own ? 1.4 : 1
            l.opacity = over ? 1 : Math.min(lit[e[0]], lit[e[1]]) * (own ? 0.85 : 0.32)
        })
        const loose = [], strong = []
        graph.web.guesses.forEach(g => {
            if (!graph.shows(g)) return
            const p = [Qt.point(at[g[0]].x, at[g[0]].y), Qt.point(at[g[1]].x, at[g[1]].y)]
            if (hl !== null && hl.guess && hl.a === g[0] && hl.b === g[1] || near && (g[0] === f || g[1] === f)) strong.push(p)
            else if (Math.min(lit[g[0]], lit[g[1]]) > 0.5) loose.push(p)
        })
        looseLines.paths = loose; strongLines.paths = strong
        graph.name(at, lit, f, near)
    }
    function name(at, lit, f, near) {            // the places' names over their notes, then the notes' own where there is room
        const heads = {}, taken = [], w = graph.width, h = graph.height
        graph.places.forEach((p, i) => {
            const t = headsRep.itemAt(i), b = F.box(graph.dots, graph.web.nodes.filter(n => n.place === p.id).map(n => n.id)), g = graph.ground[p.id]
            if (!t || !g) return
            if (b && (graph.sy({ y: b.b }) < 0 || graph.sy({ y: b.t }) > h || graph.sx({ x: b.r }) < 0 || graph.sx({ x: b.l }) > w)) return
            const x = Math.max(2, Math.min(w - t.implicitWidth - 2, (b ? (graph.sx({ x: b.l }) + graph.sx({ x: b.r })) / 2 : graph.sx(g)) - t.implicitWidth / 2))
            let y = Math.max(4, Math.min(h - 56, b ? graph.sy({ y: b.t }) - 40 : graph.sy(g) - 10))
            if (y < 40 && x + t.implicitWidth > w - tools.width - 6) y = 44
            const hits = () => taken.some(u => x < u[2] && x + t.implicitWidth > u[0] && y < u[3] && y + t.implicitHeight > u[1])
            for (let i = 0; i < 12 && hits(); i++) y += 10
            taken.push([x - 4, y, x + t.implicitWidth + 4, y + t.implicitHeight])
            heads[p.id] = { x: x, y: y, w: t.implicitWidth, h: t.implicitHeight }
        })
        graph.heads = heads
        const all = graph.full || graph.cam.k > 1.55 || graph.query !== "", want = []
        graph.web.nodes.forEach((n, i) => {
            const rank = n.id === f ? 0 : n.id === graph.openId ? 1 : near && near[n.id] ? 2 : 3 + 1 / (1 + n.ties), o = at[n.id]
            const drawn = !(rank >= 3 && !all) && !(rank > 1 && lit[n.id] < 0.4) && o.x > -10 && o.y > -10 && o.x < w + 10 && o.y < h - 20, t = drawn ? tagsRep.itemAt(i) : null
            if (t) t.must = rank < 2
            want.push({ id: n.id, x: o.x, y: o.y, r: o.r + 2, w: t ? t.width : 0, h: t ? t.implicitHeight : 0, must: rank < 2, rank: rank })
        })
        want.sort((a, b) => a.rank - b.rank)
        graph.labels = F.names(want, taken, w, h - 24)
    }

    // ── what is under the pointer ──
    function dotAt(x, y, not, more) {
        let id = "", best = 1e9
        graph.web.nodes.forEach(n => { const o = graph.dots[n.id]; if (!o || n.id === not) return; const d = Math.hypot(graph.sx(o) - x, graph.sy(o) - y); if (d < graph.radius(n) + more && d < best) { best = d; id = n.id } })
        return id
    }
    function placeAt(x, y) { return Object.keys(graph.heads).find(id => { const p = graph.heads[id]; return x > p.x - 10 && x < p.x + p.w + 10 && y > p.y - 8 && y < p.y + p.h + 8 }) ?? "" }
    function lineAt(x, y) {
        const p = id => ({ x: graph.sx(graph.dots[id]), y: graph.sy(graph.dots[id]) })
        let hit = null, best = 6
        graph.web.edges.forEach(e => { const d = F.reach(x, y, p(e[0]), p(e[1])); if (d < best) { best = d; hit = { a: e[0], b: e[1], guess: null } } })
        graph.web.guesses.forEach(g => { if (!graph.shows(g)) return; const d = F.reach(x, y, p(g[0]), p(g[1])); if (d < best) { best = d; hit = { a: g[0], b: g[1], guess: g } } })
        return hit
    }
    function look(x, y) {
        const id = graph.dotAt(x, y, "", 9), p = id ? "" : graph.placeAt(x, y), l = id || p ? null : graph.lineAt(x, y)
        if (id === graph.hot && p === graph.hotPlace && (l ? l.a + l.b : "") === (graph.hotLine ? graph.hotLine.a + graph.hotLine.b : "")) return
        graph.hot = id; graph.hotPlace = p; graph.hotLine = l
        graph.paint()
    }
    function leave() { graph.hot = ""; graph.hotPlace = ""; graph.hotLine = null; graph.paint() }
    function zoom(x, y, f) {
        const c = graph.cam, k = Math.max(0.15, Math.min(4, c.k * f)), a = x - graph.width / 2, b = y - graph.height / 2
        graph.to = null; graph.follow = false
        graph.cam = { x: c.x + a / c.k - a / k, y: c.y + b / c.k - b / k, k: k }
        graph.paint()
    }
    function tap(x, y) {
        const id = graph.dotAt(x, y, "", 9), p = id ? "" : graph.placeAt(x, y), l = id || p ? null : graph.lineAt(x, y)
        graph.hotLine = null
        if (id) graph.opened(id)
        else if (p) graph.book.openPlace(p)
        else if (l && l.guess) { if (graph.book.join(l.a, l.b)) graph.ran(l.a, l.b) }
        else if (l) graph.parted(l.a, l.b)
    }
    function drop(d) {
        const x = d.x, y = d.y
        if (d.place) graph.book.toPlace(d.id, d.place)
        else if (d.over) { if (graph.book.join(d.id, d.over)) graph.ran(d.id, d.over) }
        else if (Math.hypot(x - d.x0, y - d.y0) > 30) {
            const n = graph.book.addBeside(d.id), o = graph.dots
            if (n === "") return
            o[n] = { x: (x - graph.width / 2) / graph.cam.k + graph.cam.x, y: (y - graph.height / 2) / graph.cam.k + graph.cam.y, vx: 0, vy: 0 }
            graph.made(n)
        }
    }
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Graph of your notes. The same connections are listed under each note")

    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        Accessible.ignored: true                 // the lists beside it do the same
        cursorShape: graph.hot !== "" || graph.hotPlace !== "" || graph.hotLine ? Qt.PointingHandCursor : graph.drag && !graph.drag.id ? Qt.ClosedHandCursor : Qt.ArrowCursor
        property var from: null
        onPressed: m => hand.from = { x: m.x, y: m.y, id: graph.dotAt(m.x, m.y, "", 9), cam: graph.cam }
        onPositionChanged: m => {
            const p = hand.from
            if (!hand.pressed || !p) { graph.look(m.x, m.y); return }
            if (!graph.drag && Math.hypot(m.x - p.x, m.y - p.y) < 6) return
            graph.hot = ""; graph.hotLine = null; graph.hotPlace = ""
            if (p.id) {
                const over = graph.dotAt(m.x, m.y, p.id, 14)
                graph.drag = { id: p.id, x: m.x, y: m.y, x0: p.x, y0: p.y, over: over, place: over ? "" : graph.placeAt(m.x, m.y) }
            } else {
                graph.drag = { id: "" }
                graph.to = null; graph.follow = false
                graph.cam = { x: p.cam.x - (m.x - p.x) / p.cam.k, y: p.cam.y - (m.y - p.y) / p.cam.k, k: p.cam.k }
            }
            graph.paint()
        }
        onReleased: m => {
            const d = graph.drag
            graph.drag = null; hand.from = null
            if (!d) graph.tap(m.x, m.y); else if (d.id && graph.byId[d.id]) graph.drop(d)
            graph.paint()
        }
        onCanceled: { graph.drag = null; hand.from = null; graph.paint() }
        onExited: if (!hand.pressed) graph.leave()
        onDoubleClicked: m => { if (!graph.dotAt(m.x, m.y, "", 9) && !graph.placeAt(m.x, m.y) && !graph.lineAt(m.x, m.y)) graph.aim(false) }
        onWheel: w => graph.zoom(w.x, w.y, Math.exp((w.angleDelta.y || w.pixelDelta.y * 4) * 0.0014))
    }

    // ── drawn from the back: guesses, lines, dots, names; nothing reaches past the graph's own ground ──
    Item {
        anchors.fill: parent
        clip: true
        Shape { anchors.fill: parent; opacity: 0.45; NotesDotted { id: looseLines; strokeColor: Theme.text } }
        Shape { anchors.fill: parent; NotesDotted { id: strongLines; strokeColor: Theme.signal } }
        Repeater {
            id: linesRep
            model: graph.web.edges.length
            onItemAdded: Qt.callLater(graph.paint)
            Rectangle { property bool hot: false; antialiasing: true; transformOrigin: Item.Left; height: 1; color: hot ? Theme.signal : Theme.text }
        }
        Repeater {
            id: dotsRep
            model: graph.web.nodes.length
            onItemAdded: Qt.callLater(graph.paint)
            NotesDot {
                required property int index
                readonly property var n: graph.web.nodes[index] ?? null
                todo: !!n && n.todo
                open: !!n && n.id === graph.openId
                hot: !!n && (n.id === graph.hot || (!!graph.drag && (graph.drag.id === n.id || graph.drag.over === n.id)))
                seed: n && graph.web.nodes.length <= 160 ? F.seed(n.id) : 0
                ink: graph.ink
            }
        }
        NotesRun {
            function spot(id) { const o = graph.dots[id]; return o ? { x: graph.sx(o), y: graph.sy(o) } : null }
            a: graph.run ? spot(graph.run.a) : null
            b: graph.run ? spot(graph.run.b) : null
            t: graph.run ? graph.run.t : 0
        }
        Repeater {
            id: headsRep
            model: graph.places
            NotesText {
                required property var modelData
                readonly property var at: graph.heads[modelData.id] ?? null
                readonly property bool on: graph.sel === modelData.id || graph.hotPlace === modelData.id || (!!graph.drag && graph.drag.place === modelData.id)
                visible: at !== null
                x: at ? at.x : 0; y: at ? at.y : 0
                text: modelData.name
                color: on ? Theme.signal : Theme.text
                opacity: on ? 1 : graph.hot !== "" ? 0.45 : 0.78
                Rectangle { visible: parent.on; y: parent.height + 1; width: parent.width; height: 1.5; color: Theme.signal }
            }
        }
        Repeater {
            id: tagsRep
            model: graph.web.nodes.length
            onItemAdded: Qt.callLater(graph.paint)
            NotesTag {
                required property int index
                n: graph.web.nodes[index] ?? null
                at: n ? graph.labels[n.id] ?? null : null
                ground: graph.ink
            }
        }
        Rectangle {                                  // the line being drawn
            readonly property var from: graph.drag && graph.drag.id ? graph.dots[graph.drag.id] ?? null : null
            readonly property real x0: from ? graph.sx(from) : 0; readonly property real y0: from ? graph.sy(from) : 0
            visible: from !== null
            antialiasing: true
            transformOrigin: Item.Left
            x: x0; y: y0 - height / 2
            width: from ? Math.hypot(graph.drag.x - x0, graph.drag.y - y0) : 0
            height: 1.5
            rotation: from ? Math.atan2(graph.drag.y - y0, graph.drag.x - x0) * 180 / Math.PI : 0
            color: Theme.signal
        }
    }
    NotesText {
        id: say
        role: "sub"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        text: {
            const d = graph.drag, l = graph.hotLine
            if (d && d.id) return d.place ? qsTr("Let go to move it to %1").arg(NotesVault.nameOf(d.place)) : d.over ? qsTr("Let go to join it to %1").arg(graph.book.title(d.over)) : qsTr("Let go here for a new note")
            if (l) return !l.guess ? qsTr("Click to cut") : l.guess[2] === "window" ? qsTr("Click to join: same window") : l.guess[2] === "names" ? qsTr("Click to join: one names the other") : qsTr("Click to join: both say %1").arg(l.guess[3])
            return graph.web.guesses.length > 0 && graph.web.edges.length === 0 ? qsTr("Dotted lines are guesses. Click one to keep it") : ""
        }
    }
    Row {
        id: tools
        anchors { right: parent.right; rightMargin: -8; top: parent.top; topMargin: -2 }
        InkwellButton { icon: "fit"; label: qsTr("See everything"); onPicked: { if (graph.sel !== "") graph.book.openPlace(graph.sel); graph.aim(false) } }
        InkwellButton { icon: graph.full ? "narrow" : "widen"; label: graph.full ? qsTr("Back to the note") : qsTr("The graph on the whole page"); onPicked: graph.fullAsked() }
        InkwellButton { visible: graph.full; icon: "close"; label: qsTr("Close"); onPicked: graph.closeAsked() }
    }
}
