pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "../../../services/frame/FrameRoom.js" as FrameRoom
import "../../../services/frame/WindowFill.js" as Fill
import "../../../services/widgets/FrameShapes.js" as FrameShapes
import "../../../services/herdr/HeartBeat.js" as HB

// FramePanels — the desktop widgets that hang from the screen frame on one display (place: "frame"). Each has a home on the
// frame, nearest to where it was put on the desktop. When a window covers that, it slides along the frame, takes a smaller
// shape or another edge, or folds into the frame; when home is free again it goes back. FrameRoom.js decides and moves them,
// Ui.framePanels tells the frame which bays to draw, FramePanel holds the content. Nothing ticks while all stand still.
Item {
    id: root
    required property var screen
    required property string outputName
    required property BezelContour outline
    required property color ground

    // over a window (FrameOver): the same widgets, simply there. That fades them, and draws no frame
    property bool over: false
    property var guest: null                      // the window under them
    property point shift: Qt.point(0, 0)          // where that surface begins
    readonly property bool overFull: over && outline.bare
    readonly property bool editing: !over && WidgetLayoutService.editMode
    readonly property bool on: !WidgetLayoutService.editMode && root.width > 100 && root.height > 100
    readonly property var own: WidgetLayoutService.frameWidgets(outputName)
    readonly property var widgets: suit.all.slice().sort((a, b) => FrameShapes.rank(a.type) - FrameShapes.rank(b.type))
    readonly property var opening: [outline.x0, outline.y0, outline.x1, outline.y1]
    readonly property real margin: Math.max(34, outline.corner.reach * 2 + 6)

    // delegates stay while the widgets are the same ones
    property var ids: []
    function _syncIds() { const now = widgets.map(w => w.id); if (now.join("|") !== ids.join("|")) ids = now }
    onWidgetsChanged: { _syncIds(); later() }

    // ── agents: how many lines the heart monitor needs, and the marks they leave when it is folded away ──
    readonly property bool agentsHere: (editing ? WidgetLayoutService.widgetsFor(outputName) : widgets).some(w => w.type === "herdr") || suit.work
    UsersDemand { service: HerdrService; active: root.agentsHere }
    readonly property var agents: agentsHere && HerdrService.available ? HB.rows(HerdrService.allWorkspaces) : []
    readonly property var crew: HB.count(agents)
    readonly property string crewKey: crew.rows + "," + crew.helpers
    onCrewKeyChanged: later()

    // ── the app a window belongs to may bring its own widgets ──
    FrameSuit { id: suit; own: root.own; host: root.editing ? null : root.host; opening: root.opening; homes: root.ownHomes; agents: root.crew.rows > 0 }
    readonly property var ownHomes: FrameRoom.homes(opening, own.map(w => _item(w)), [], margin)
    function _item(w) { return { id: w.id, edge: w.edge || "", rect: { x: w.x, y: w.y, w: w.w, h: w.h }, shapes: FrameShapes.shapes(w, opening[2] - opening[0], opening[3] - opening[1], margin, crew) } }

    // ── what is in the way ──
    UsersDemand { service: WindowRoom; active: root.on && root.widgets.length > 0 && !root.overFull && (WidgetLayoutService.makeRoom || WindowMatch.on) }
    readonly property var windows: !root.on || root.overFull || !WidgetLayoutService.makeRoom ? [] : WindowRoom.on(root.screen).filter(w => !root.over || w.address !== root.guest?.address)
    readonly property var bars: over ? (overFull ? [] : frameBars) : frameBars.concat(WidgetLayoutService.deskWidgets(outputName).map(w => ({ x: w.x, y: w.y, w: w.w, h: w.h })))
    readonly property var frameBars: {
        const o = opening, W = width, H = height, out = [], bays = outline.barBays()
        if (bays) {
            for (const b of bays.top) out.push({ x: b.x0, y: o[1], w: b.x1 - b.x0, h: b.depth })
            for (const b of bays.bot) out.push({ x: b.x0, y: o[3] - b.depth, w: b.x1 - b.x0, h: b.depth })
            for (const b of bays.left) out.push({ x: o[0], y: b.x0, w: b.depth, h: b.x1 - b.x0 })
            for (const b of bays.right) out.push({ x: o[2] - b.depth, y: b.x0, w: b.depth, h: b.x1 - b.x0 })
        }
        // bars and corners that float off the frame
        const top = ShellState.barInFrame("top") ? 0 : ShellState.topBarReservedHeight, bottom = ShellState.barInFrame("bottom") ? 0 : ShellState.bottomBarReservedHeight
        const left = ShellState.barExclusiveExtent("left", outputName), right = ShellState.barExclusiveExtent("right", outputName)
        if (top > o[1]) out.push({ x: 0, y: 0, w: W, h: top })
        if (bottom > H - o[3]) out.push({ x: 0, y: H - bottom, w: W, h: bottom })
        if (left > 0) out.push({ x: 0, y: 0, w: o[0] + left, h: H })
        if (right > 0) out.push({ x: o[2] - right, y: 0, w: W - o[2] + right, h: H })
        for (const c of ["tl", "tr", "bl", "br"]) {
            const s = Ui.cornerSizes[outputName + ":" + c]
            if (s) out.push({ x: c[1] === "l" ? 0 : W - s.w, y: c[0] === "t" ? 0 : H - s.h, w: s.w, h: s.h })
        }
        return out
    }
    readonly property string barsKey: JSON.stringify(bars)
    onWindowsChanged: later()
    onBarsKeyChanged: later()
    onOpeningChanged: later()
    onOnChanged: later()

    // ── a window alone here ── the frame takes its look. The widgets lie over it (FrameOver), or it leaves them a strip
    // (ScreenBezelLayer reserves that), or they fold away: as chosen for all windows or for its app (WindowMatch.seatFor)
    readonly property var items: widgets.filter(w => suit.meant[w.id] === true && asleep[w.id] !== true).map(w => _item(w))
    onItemsChanged: later()
    readonly property var rails: ["top", "bottom", "left", "right"].filter(e => ShellState.barExclusiveExtent(e, outputName) > 0 && (e === "left" || e === "right" || !ShellState.barInFrame(e)))
    readonly property var here: on && !over && WindowMatch.on && own.length > 0 && width > 100 ? WindowRoom.own(root.screen) : []
    readonly property var alone: Fill.alone(here, opening, strip)
    readonly property var host: over ? guest : alone ?? Fill.keeper(here, c => WindowMatch.roomFor(c.class) === "beside")      // whose app decides on the strip and the widgets
    readonly property string seat: host ? WindowMatch.seatFor(host.class) : ""
    readonly property var under: !over && alone && seat === "over" ? alone : null      // for FrameOver; here they are folded meanwhile
    onUnderChanged: later()
    property var strip: null
    readonly property var wanted: {
        if (seat !== "beside" || !WidgetLayoutService.makeRoom || over) return null
        const by = {}
        for (const it of items) by[it.id] = it.shapes
        return Fill.strip(FrameRoom.homes(opening, items, bars.map(r => ({ r: r, gap: FrameRoom.PANEL_GAP })), margin), by, opening, rails)
    }
    readonly property string wantedKey: JSON.stringify(wanted)
    onWantedKeyChanged: Qt.callLater(() => root.strip = root.wanted)      // later: the strip decides what "alone" means
    readonly property var match: alone ? { address: alone.address, title: alone.title || "", x: alone.at[0], y: alone.at[1], w: alone.size[0], h: alone.size[1], over: false } : null
    readonly property string matchKey: JSON.stringify(match)
    onMatchKeyChanged: if (!over) WindowMatch.show(outputName, match)

    // ── while the widgets are being edited ── the editor shows them (DesktopWidgetsLayer), the frame only has their bays
    readonly property var room: editing && width > 100 ? { o: opening, margin: margin, bars: frameBars, crew: crew, ground: String(ground) } : null
    onRoomChanged: if (!over) FrameDock.setRoom(outputName, room)
    readonly property var seats: FrameDock.seats[outputName] ?? null
    readonly property var docking: FrameDock.docking && FrameDock.docking.output === outputName ? FrameDock.docking : null
    readonly property string lifted: FrameDock.lifted && FrameDock.lifted.output === outputName ? FrameDock.lifted.id : ""
    property var held: null                       // the dragged widget's spot, also while its bay goes back in
    property real pull: docking ? 1 : 0           // how far the bay under it has come out
    Behavior on pull { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
    onDockingChanged: { if (docking) held = docking; edit() }
    onSeatsChanged: edit()
    onLiftedChanged: edit()
    onPullChanged: edit()
    function edit() {
        if (!editing || !seats) return
        const now = {}
        for (const id in seats) if (id !== lifted) now[id] = FrameRoom.resting(seats[id])
        goals = Object.assign({}, seats)
        if (held && pull > 0 && !now[held.id]) { const d = FrameRoom.resting(held.spot); now[held.id] = Object.assign(d, { deep: d.deep * pull }) }
        trips = ({})
        drawn = now
        show()
    }

    // ── deciding ──
    property var goals: ({})
    property var trips: ({})
    property var drawn: ({})
    property var asleep: ({})                     // widget id → it has nothing to show now and says so (dormant)
    function setAsleep(id, on) { if ((asleep[id] === true) === on) return; asleep = Object.assign({}, asleep, { [id]: on }); later() }
    property bool _placed: false
    function later() { if (!settle.running) settle.start() }
    Timer { id: settle; interval: 90; running: true; onTriggered: root.place() }

    function place() {
        if (width < 100 || height < 100) return
        if (editing) return edit()
        const o = opening
        const next = FrameRoom.solve(o, on && !under ? items : [], windows, bars, goals, margin), trip = Object.assign({}, trips), now = Object.assign({}, drawn)
        for (const w of widgets) if (!next[w.id]) next[w.id] = Object.assign({}, goals[w.id] || { edge: "top", at: o[0] + 200, w: w.w, h: w.h, style: w.style || "", shape: 0 }, { folded: true })
        for (const id in now) if (!next[id]) { delete now[id]; delete trip[id] }
        for (const id in next) {
            if (FrameRoom.same(goals[id], next[id]) && now[id]) continue
            const from = now[id] || FrameRoom.resting(Object.assign({}, next[id], { folded: true }))
            if (next[id].folded && from.deep < 1) { delete trip[id]; now[id] = FrameRoom.resting(next[id]); continue }
            const others = Object.keys(now).filter(k => k !== id && now[k].deep > 1).map(k => FrameRoom.drawnRect(o, now[k]))
                .concat(Object.keys(next).filter(k => k !== id && !next[k].folded).map(k => FrameRoom.rect(o, next[k])), bars)
            trip[id] = FrameRoom.journey(o, from, next[id], others)
            now[id] = from
        }
        goals = next
        // with motion off, and while the shell starts, everything is simply there
        if (over || Theme.animMs(100) === 0) { for (const id in next) now[id] = FrameRoom.resting(next[id]); trips = ({}) }
        else trips = trip
        drawn = now
        _placed = true
        show()
    }

    // ── moving ──
    Timer {
        id: ticker
        interval: 16; repeat: true
        running: Object.keys(root.trips).length > 0
        property real last: 0
        onRunningChanged: last = 0
        onTriggered: {
            const t = Date.now(), dt = last > 0 ? Math.min(0.05, (t - last) / 1000) : 0.016
            last = t
            root.step(dt * 100 / Math.max(1, Theme.animMs(100)))
        }
    }
    function step(dt) {
        const next = {}, now = Object.assign({}, drawn), o = opening
        for (const id in trips) {
            const at = FrameRoom.rect(o, trips[id].to)
            const clear = trips[id].to.folded || !Object.keys(now).some(k => k !== id && now[k].deep > 1 && FrameRoom.hits(at, FrameRoom.drawnRect(o, now[k]), 8))
            const r = FrameRoom.step(trips[id], dt, clear)
            now[id] = r.drawn
            if (r.trip) next[id] = r.trip
        }
        drawn = now
        trips = next
        show()
    }
    function show() { if (!over) Ui.setFramePanels(outputName, Object.keys(drawn).some(k => drawn[k].deep >= 1) ? FrameRoom.bays(Object.values(drawn)) : null) }
    Component.onCompleted: _syncIds()
    Component.onDestruction: if (!over) { Ui.setFramePanels(outputName, null); FrameDock.setRoom(outputName, null); WindowMatch.show(outputName, null) }

    readonly property var edges: [...new Set(widgets.map(w => goals[w.id]?.edge).filter(e => e))]
    readonly property var boxes: Object.values(drawn).filter(d => d.deep > 1).map(d => FrameRoom.drawnRect(opening, d))

    // ── content ──
    readonly property var regions: masks.instances
    Variants {
        id: masks
        model: root.ids
        Region {
            required property var modelData
            readonly property var d: root.drawn[modelData] ?? null
            readonly property var r: root.on && d && d.deep > 1 && d.ink > 0.9 ? FrameRoom.drawnRect(root.opening, d) : ({ x: 0, y: 0, w: 0, h: 0 })
            x: r.x - root.shift.x; y: r.y - root.shift.y; width: r.w; height: r.h
        }
    }
    Repeater {
        id: faces
        model: root.ids
        FramePanel {
            id: face
            required property var modelData
            widget: root.widgets.find(w => w.id === modelData) || ({ id: modelData, type: "clock", x: 0, y: 0, w: 100, h: 100 })
            drawn: root.on ? root.drawn[modelData] ?? null : null
            opening: root.opening
            outputName: root.outputName
            ground: root.ground
            kept: root.on && ["visualizer", "lyrics"].includes(widget.type) && (dormant || root.asleep[modelData] === true || !root._placed)
            onDormantChanged: root.setAsleep(modelData, dormant)
        }
    }

    // the agents when there is no room for them: one mark each in the frame's edge
    FrameAgentMarks {
        readonly property var herdr: root.widgets.find(w => w.type === "herdr") ?? null
        readonly property var spot: herdr ? root.drawn[herdr.id] ?? null : null
        visible: root.on && !root.over && !root.under && spot !== null && spot.deep < 1 && root.agents.length > 0
        agents: root.agents.filter(r => !r.helper).map(r => r.agent)
        edge: spot ? spot.edge : "bottom"
        at: spot ? spot.at : 0
        opening: root.opening
        area: Qt.size(root.width, root.height)
    }
}
