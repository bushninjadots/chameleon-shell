pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// GridOverview — the bar's workspace overview body in two layouts that share the same data and interaction code:
//   strip (default) — ONE horizontal row of shallow screen-proportioned bays, scrolling sideways when they overflow;
//   pins            — a compact responsive grid of all workspace pins (5 across), current accent, live previews.
// Live miniatures are grabbable card→card; a click focuses a window, a middle click closes it, an empty card switches
// workspace and asks the host to close, +NEW opens one empty. It never calls Hypr itself: the host wires the signals.
Item {
    id: view
    // data from the host
    property bool open: false
    property bool live: true
    property string style: "strip"              // strip | pins, from the module's overviewStyle override
    property bool showNewSlot: true
    property real maxHeight: 10000              // pins: the bay's room before it scrolls vertically
    property var workspaces: []                 // [{ id, name }] on this monitor
    property var clients: []                    // Hypr.clients
    property int activeId: -1
    property string focusedAddress: ""
    property var screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
    property var reserved: [0, 0, 0, 0]
    property string wallpaper: ""
    property bool leaveCloses: true             // the bar popout closes when the pointer leaves the bay + header
    signal goWorkspace(int id)
    signal focusWindow(string addr)
    signal moveWindow(string addr, int ws)
    signal closeWindowRequested(string addr)
    signal closeRequested()

    // layout
    readonly property var slotList: view.showNewSlot ? OM.barSlots(view.workspaces)
        : (view.workspaces || []).map(w => ({ id: w.id, name: String(w.name || ""), fresh: false }))
    readonly property bool pins: view.style === "pins"
    readonly property var metrics: OM.cardMetrics(view.screenRect, view.style,
        view.pins && view.pinCols > 0 ? Math.floor((view.width - view.gap * (view.pinCols - 1)) / view.pinCols) : 188)
    readonly property int cardW: view.metrics.w
    readonly property int cardH: view.metrics.h
    readonly property int gap: view.pins ? 12 : 8
    readonly property int padY: view.pins ? 14 : 10
    readonly property int rowW: OM.rowWidth(view.slotList.length, view.screenRect, view.gap)
    readonly property int pinCols: OM.gridCols(view.slotList.length, view.screenRect, view.width, view.gap, 104)
    readonly property int gridRows: view.pinCols > 0 ? Math.ceil(view.slotList.length / view.pinCols) : 0
    readonly property int gridW: OM.gridWidth(view.pinCols, view.screenRect, view.gap, view.cardW)
    readonly property int gridH: OM.gridHeight(view.slotList.length, view.pinCols, view.screenRect, view.gap, view.cardW)
    readonly property var activeRep: view.pins ? pinRep : cardRep

    // state
    property int focusCard: 0
    property int focusWin: -1
    property string dragAddr: ""
    property int dropWs: -1
    property var drag: null
    property bool dragActive: false
    readonly property bool dragging: view.dragActive
    property real clock: 0
    readonly property int revealDur: 200
    readonly property int stagger: 18
    readonly property real clockEnd: view.revealDur + Math.min(8, Math.max(0, view.slotList.length - 1)) * view.stagger
    readonly property bool shown: view.open || view.clock > 0

    implicitHeight: view.pins ? Math.min(view.gridH + view.padY * 2, view.maxHeight) : view.cardH + view.padY * 2
    implicitWidth: parent ? parent.width : view.rowW
    focus: true
    activeFocusOnTab: true
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Workspace overview, ") + view.slotList.length + qsTr(" workspaces")

    function revealFor(i) { return OM.phase(view.clock, Math.min(i, 8) * view.stagger, view.revealDur) }

    // ---- card geometry / keyboard ----
    function cardItem(i) { return i >= 0 && i < view.activeRep.count ? view.activeRep.itemAt(i) : null }
    function rowX() { return Math.max(0, (flick.width - view.rowW) / 2) }
    function ensureCard(i) {
        if (i < 0 || i >= view.slotList.length) return
        if (view.pins) {
            const c = view.cardItem(i)
            if (!c || pinFlick.height <= 0) return
            const max = Math.max(0, pinFlick.contentHeight - pinFlick.height)
            let cy = pinFlick.contentY
            if (c.y < cy) cy = c.y
            else if (c.y + c.height > cy + pinFlick.height) cy = c.y + c.height - pinFlick.height
            pinFlick.contentY = Math.max(0, Math.min(max, cy))
            return
        }
        if (flick.width <= 0) return
        const x = view.rowX() + i * (view.cardW + view.gap)
        const max = Math.max(0, flick.contentWidth - flick.width)
        let cx = flick.contentX
        if (x < cx) cx = x
        else if (x + view.cardW > cx + flick.width) cx = x + view.cardW - flick.width
        flick.contentX = Math.max(0, Math.min(max, cx))
    }
    function pick(i) {
        const s = view.slotList[i]
        if (!s) return
        if (s.id > 0) { view.goWorkspace(s.id); view.closeRequested() }
    }
    function moveCard(d) {
        const n = view.slotList.length
        if (!n) return
        view.focusCard = OM.wrap(view.focusCard + d, n)
        view.focusWin = -1
        view.ensureCard(view.focusCard)
    }
    function stepWindow(d) {
        const s = view.slotList[view.focusCard]
        if (!s) return
        const n = OM.windowsOn(view.clients, s.id).length
        if (!n) { view.focusWin = -1; return }
        view.focusWin = view.focusWin < 0 ? (d > 0 ? 0 : n - 1) : OM.wrap(view.focusWin + d, n)
    }
    function selectedWindow() {
        const s = view.slotList[view.focusCard]
        if (!s || view.focusWin < 0) return null
        const wins = OM.windowsOn(view.clients, s.id)
        return view.focusWin < wins.length ? wins[view.focusWin] : null
    }
    function activate() {
        const w = view.selectedWindow()
        if (w) view.focusWindow(String(w.address || ""))
        else view.pick(view.focusCard)
    }
    function closeWindow(addr) { if (addr) view.closeWindowRequested(addr) }

    // ---- open / close reveal ----
    NumberAnimation { id: clockAnim; target: view; property: "clock" }
    function runClock(to) {
        clockAnim.stop()
        const ms = Theme.animMs(Math.abs(to - view.clock))
        if (ms <= 0) { view.clock = to; return }
        clockAnim.to = to; clockAnim.duration = ms; clockAnim.start()
    }
    onOpenChanged: {
        if (view.open) {
            view.cancelDrag()
            view.focusCard = Math.max(0, OM.indexOfId(view.slotList, view.activeId))
            view.focusWin = -1
            view.forceActiveFocus()
            view.runClock(view.clockEnd)
            Qt.callLater(() => {
                view.ensureCard(view.focusCard)
                if (view.pins) pinFlick.returnToBounds()
                else flick.returnToBounds()
            })
        } else {
            view.cancelDrag()
            leaveTimer.stop()
            view.runClock(0)
        }
    }
    onFocusCardChanged: if (view.open) view.ensureCard(view.focusCard)
    onPinColsChanged: if (view.open) Qt.callLater(() => view.ensureCard(view.focusCard))
    onSlotListChanged: if (view.open) {
        view.focusCard = Math.min(view.focusCard, Math.max(0, view.slotList.length - 1))
        Qt.callLater(() => view.ensureCard(view.focusCard))
    }
    Component.onCompleted: if (view.open) {
        view.focusCard = Math.max(0, OM.indexOfId(view.slotList, view.activeId))
        view.clock = view.clockEnd
        Qt.callLater(() => { view.forceActiveFocus(); view.ensureCard(view.focusCard) })
    }

    // ---- pointer-leave close (panel = bay + the page header above it), a short grace, never mid-drag ----
    readonly property bool hoverInside: topHover.hovered || (view.pins ? pinHover.hovered : bodyHover.hovered)
    onHoverInsideChanged: {
        if (view.hoverInside) leaveTimer.stop()
        else if (view.open && view.leaveCloses && !view.dragging) leaveTimer.restart()
    }
    onDraggingChanged: if (!view.dragging && view.open && view.leaveCloses && !view.hoverInside) leaveTimer.restart()
    Timer {
        id: leaveTimer
        interval: 420
        onTriggered: if (view.open && view.leaveCloses && !view.dragging && !view.hoverInside) view.closeRequested()
    }
    Item {                                   // header strip above the bay keeps the panel open while the pointer is on it
        id: topHalo
        x: 0; y: -52; width: view.width; height: 52
        HoverHandler { id: topHover; blocking: false }
    }

    // ---- grabbing / drag & drop (adapted from OverviewContent's stage logic, card targets only) ----
    function inItem(it, x, y, pad) {
        const p = it.mapToItem(view, 0, 0), m = pad || 0
        return x >= p.x - m && x <= p.x + it.width + m && y >= p.y - m && y <= p.y + it.height + m
    }
    function cardAt(x, y) {
        for (let i = 0; i < view.activeRep.count; i++) { const c = view.activeRep.itemAt(i); if (c && view.inItem(c, x, y)) return c }
        return null
    }
    function grab(card, r, src, x, y) {
        const p = src.mapToItem(view, 0, 0)
        view.drag = { rect: r, from: card.wsId, x0: x, y0: y, ox: x - p.x, oy: y - p.y,
                      sx: p.x, sy: p.y, w: src.width, h: src.height, moved: false, target: null }
    }
    function dragTo(x, y) {
        const d = view.drag
        if (!d) return
        if (!d.moved) {
            if (Math.hypot(x - d.x0, y - d.y0) <= 5) return
            d.moved = true
            view.dragActive = true
            view.dragAddr = d.rect.addr
            ghost.lift(d.rect, d.sx, d.sy, d.w, d.h)
        }
        const c = view.cardAt(x, y)
        view.dropWs = c && c.wsId !== d.from ? c.wsId : -1
        ghost.follow(x - d.ox, y - d.oy, c ? 0.55 : 1)
        d.target = c
    }
    function release() {
        const d = view.drag
        view.drag = null; view.dragActive = false; view.dropWs = -1
        if (!d) return
        if (!d.moved) {                       // a click, not a drag: focus the window
            if (d.rect.addr) view.focusWindow(d.rect.addr)
            return
        }
        view.dragAddr = ""
        const addr = d.rect.addr
        if (d.target && d.target.wsId !== d.from) {
            view.moveWindow(addr, d.target.wsId)
            const c = d.target.mapToItem(view, d.target.width / 2, d.target.height / 2)
            ghost.land(c.x - ghost.width * 0.4, c.y - ghost.height * 0.35, 0.1, false)
        } else ghost.land(d.sx, d.sy, 1, false)
    }
    function cancelDrag() {
        if (view.drag && view.drag.moved) ghost.land(view.drag.sx, view.drag.sy, 1, false)
        view.drag = null; view.dragActive = false; view.dragAddr = ""; view.dropWs = -1
    }

    // ---- keyboard ----
    function handleKey(e) {
        const k = e.key
        if (k === Qt.Key_Left || k === Qt.Key_Right) { view.moveCard(k === Qt.Key_Right ? 1 : -1); return true }
        if (k === Qt.Key_Down || k === Qt.Key_Up) { view.stepWindow(k === Qt.Key_Down ? 1 : -1); return true }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) { view.activate(); return true }
        if (k === Qt.Key_Escape) { view.closeRequested(); return true }
        if (k === Qt.Key_Tab) { view.moveCard(e.modifiers & Qt.ShiftModifier ? -1 : 1); return true }
        if (k === Qt.Key_Backtab) { view.moveCard(-1); return true }
        if (k === Qt.Key_Home) { view.focusCard = 0; view.focusWin = -1; view.ensureCard(0); return true }
        if (k === Qt.Key_End) { view.focusCard = Math.max(0, view.slotList.length - 1); view.focusWin = -1; view.ensureCard(view.focusCard); return true }
        return false
    }
    Keys.onPressed: e => { if (view.handleKey(e)) e.accepted = true }
    // when the host's panel owns focus (standalone popup), the shortcuts still drive the bay
    Shortcut { enabled: view.open && !view.activeFocus; sequence: "Left"; onActivated: view.moveCard(-1) }
    Shortcut { enabled: view.open && !view.activeFocus; sequence: "Right"; onActivated: view.moveCard(1) }
    Shortcut { enabled: view.open && !view.activeFocus; sequence: "Up"; onActivated: view.stepWindow(-1) }
    Shortcut { enabled: view.open && !view.activeFocus; sequence: "Down"; onActivated: view.stepWindow(1) }
    Shortcut { enabled: view.open && !view.activeFocus; sequences: ["Return", "Enter", "Space"]; onActivated: view.activate() }
    Shortcut { enabled: view.open && !view.activeFocus; sequence: "Escape"; onActivated: view.closeRequested() }

    // ---- scene: strip = one flickable row (never wrapped); pins = a flickable grid, all workspaces ----
    Flickable {
        id: flick
        visible: !view.pins
        x: 0; y: view.padY
        width: view.width; height: view.cardH
        contentWidth: Math.max(width, view.rowW)
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        interactive: contentWidth > width + 1
        HoverHandler { id: bodyHover; blocking: false }

        Row {
            id: row
            x: view.rowX()
            y: 0
            spacing: view.gap
            Repeater {
                id: cardRep
                model: view.pins ? [] : view.slotList
                GridCard {
                    required property var modelData
                    slot: modelData
                    host: view
                }
            }
        }

        WheelHandler {
            orientation: Qt.Vertical | Qt.Horizontal
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            enabled: !view.pins && view.open && flick.contentWidth > flick.width + 1
            onWheel: e => {
                const px = e.pixelDelta.x || e.pixelDelta.y
                const a = Math.abs(e.angleDelta.x) >= Math.abs(e.angleDelta.y) ? e.angleDelta.x : e.angleDelta.y
                const delta = px !== 0 ? px : (a / 120) * (view.cardW + view.gap) * 0.8
                flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX - delta))
                e.accepted = true
            }
        }
    }

    Flickable {
        id: pinFlick
        visible: view.pins
        x: 0; y: view.padY
        width: view.width
        height: Math.max(0, view.implicitHeight - view.padY * 2)
        contentWidth: width
        contentHeight: view.gridH
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        interactive: contentHeight > height + 1
        HoverHandler { id: pinHover; blocking: false }

        Grid {
            id: pinGrid
            x: Math.max(0, (pinFlick.width - view.gridW) / 2)
            y: 0
            columns: view.pinCols
            rowSpacing: view.gap
            columnSpacing: view.gap
            Repeater {
                id: pinRep
                model: view.pins ? view.slotList : []
                GridCard {
                    required property var modelData
                    slot: modelData
                    host: view
                }
            }
        }
    }

    DragGhost {
        id: ghost
        z: 100
        live: view.live && view.shown
    }
}
