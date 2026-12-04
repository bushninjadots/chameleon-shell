pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "OverviewMath.js" as OM

// OverviewContent — the workspace overview's visual content (port of the pen.dev sandbox switcher), a plain Item so a
// PanelWindow can host it and the offscreen check can mount it. Stage (selected workspace, windows grabbable) over a
// strip of live miniatures with a spring selection frame, hint row, drag ghost. It never calls Hypr itself: the host
// wires the signals to the compositor.
Item {
    id: view
    // data from the host
    property bool open: false
    property bool live: true                   // host visible: no frame work otherwise
    property var workspaces: []                // [{ id, name }] on this monitor
    property var clients: []                   // Hypr.clients
    property int activeId: -1
    property string focusedAddress: ""
    property var screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
    property var reserved: [0, 0, 0, 0]
    property string wallpaper: ""
    signal closeRequested()
    signal goWorkspace(int id)
    signal focusWindow(string addr)
    signal moveWindow(string addr, int ws)
    signal placeWindow(string addr, int ws, real x, real y)   // a floating window dropped at a spot on the stage
    signal closeWindowRequested(string addr)

    // state
    readonly property var slotList: OM.slots(view.workspaces)
    property int selected: 0
    readonly property int thumbW: OM.thumbWidth(view.width, view.slotList.length)
    readonly property int stageW: OM.stageWidth(view.width, view.height)
    property string dragAddr: ""
    property int dropWs: -1
    property bool stageDrop: false
    property var drag: null
    property int dwellIdx: -1
    // open clock in design ms: scrim + stage 0..220, thumb i starts at i * 30, hint at 100
    property real clock: 0
    readonly property real clockEnd: 220 + Math.max(30 * view.slotList.length, 100)
    readonly property bool shown: view.open || view.clock > 0

    function thumbX(i) { return 6 + i * (view.thumbW + 12) }
    function select(i, snap) {
        const n = view.slotList.length
        if (!n) return
        i = OM.wrap(i, n)
        const dir = i === view.selected ? 0 : i > view.selected ? 1 : -1
        view.selected = i
        stage.show(view.slotList[i].id, snap ? 0 : dir)
        bracket.place(view.thumbX(i), view.thumbX(i) + view.thumbW, snap === true)
    }
    function go(id) { if (id > 0) view.goWorkspace(id) }
    function hoverThumb(i) { if (!view.drag && i !== view.selected) view.select(i) }
    function closeWindow(addr) { if (addr) view.closeWindowRequested(addr) }
    function carry(d) {                         // Shift+arrow: take the focused window along
        const n = view.slotList.length
        if (!view.focusedAddress || !n) return
        const i = OM.wrap(view.selected + d, n)
        view.moveWindow(view.focusedAddress, view.slotList[i].id)
        view.select(i)
    }

    // ---- grabbing (sandbox pointerdown / pointermove / pointerup) ----
    function inItem(it, x, y, pad) {
        const p = it.mapToItem(view, 0, 0), m = pad || 0
        return x >= p.x - m && x <= p.x + it.width + m && y >= p.y - m && y <= p.y + it.height + m
    }
    function thumbAt(x, y) {
        for (let i = 0; i < thumbRep.count; i++) { const t = thumbRep.itemAt(i); if (t && view.inItem(t, x, y)) return t }
        return null
    }
    function grab(r, src, x, y) {
        const p = src.mapToItem(view, 0, 0)
        view.drag = { rect: r, from: stage.wsId, x0: x, y0: y, ox: x - p.x, oy: y - p.y, sx: p.x, sy: p.y,
                      w: src.width, h: src.height, moved: false, target: null }
    }
    function dragTo(x, y) {
        const d = view.drag
        if (!d) return
        if (!d.moved) {
            if (Math.hypot(x - d.x0, y - d.y0) <= 5) return
            d.moved = true
            view.dragAddr = d.rect.addr
            ghost.lift(d.rect, d.sx, d.sy, d.w, d.h)
        }
        const t = view.thumbAt(x, y)
        const onStage = !t && view.inItem(stage.canvas, x, y, 4)
        view.dropWs = t && t.wsId !== d.from ? t.wsId : -1
        view.stageDrop = onStage
        ghost.follow(x - d.ox, y - d.oy, t ? 0.55 : 1)
        if (t && t.index !== view.selected) {   // spring-loaded: dwell on a thumbnail to open it on the stage
            if (view.dwellIdx !== t.index) { view.dwellIdx = t.index; dwell.restart() }
        } else if (!t) { dwell.stop(); view.dwellIdx = -1 }
        d.target = t ? { ws: t.wsId, item: t } : onStage ? { stage: true, x: x, y: y } : null
    }
    function release() {
        const d = view.drag
        view.drag = null
        dwell.stop(); view.dwellIdx = -1; view.dropWs = -1; view.stageDrop = false
        if (!d) return
        if (!d.moved) { if (d.rect.addr) view.focusWindow(d.rect.addr); return }   // a click focuses the window
        view.dragAddr = ""
        const addr = d.rect.addr
        if (d.target && d.target.ws) {
            if (d.target.ws !== d.from) view.moveWindow(addr, d.target.ws)
            const it = d.target.item, c = it.mapToItem(view, it.width / 2, it.height / 2)
            ghost.land(c.x - ghost.width * 0.3, c.y - ghost.height * 0.3, 0.1, false)
        } else if (d.target && d.target.stage) {
            const ws = stage.wsId
            if (d.rect.floating) {
                const o = stage.canvas.mapToItem(view, 0, 0), k = stage.miniW / Math.max(1, view.screenRect.w)
                view.placeWindow(addr, ws, Math.round((d.target.x - d.ox - o.x) / k + view.screenRect.x),
                                 Math.round((d.target.y - d.oy - o.y) / k + view.screenRect.y))
            } else if (ws !== d.from) view.moveWindow(addr, ws)
            ghost.land(ghost.x, ghost.y, 1, true)
        } else ghost.land(d.sx, d.sy, 1, false)
    }
    function cancelDrag() {
        if (view.drag && view.drag.moved) ghost.land(view.drag.sx, view.drag.sy, 1, false)
        view.drag = null; view.dragAddr = ""; view.dropWs = -1; view.stageDrop = false
        dwell.stop(); view.dwellIdx = -1
    }
    Timer { id: dwell; interval: 420; onTriggered: if (view.drag && view.dwellIdx >= 0) view.select(view.dwellIdx) }

    // ---- open / close ----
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
            const i = OM.indexOfId(view.slotList, view.activeId)
            view.selected = Math.max(0, i)
            view.select(view.selected, true)
            view.forceActiveFocus()
            view.runClock(view.clockEnd)
        } else {
            view.cancelDrag()
            view.runClock(0)
        }
    }
    onSlotListChanged: if (view.shown) view.select(Math.min(view.selected, view.slotList.length - 1), true)
    onThumbWChanged: if (view.shown) bracket.place(view.thumbX(view.selected), view.thumbX(view.selected) + view.thumbW, true)
    Component.onCompleted: if (view.open) { view.select(Math.max(0, OM.indexOfId(view.slotList, view.activeId)), true); view.clock = view.clockEnd }

    // ---- keyboard ----
    focus: true
    activeFocusOnTab: true
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Workspace overview")
    Keys.onPressed: e => {
        const k = e.key
        let used = true
        if (k === Qt.Key_Right || k === Qt.Key_Left || k === Qt.Key_Down || k === Qt.Key_Up) {
            const d = k === Qt.Key_Right || k === Qt.Key_Down ? 1 : -1
            if (e.modifiers & Qt.ShiftModifier) view.carry(d)
            else view.select(view.selected + d)
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            view.go(view.slotList[view.selected] ? view.slotList[view.selected].id : -1)
        } else if (k === Qt.Key_Escape) view.closeRequested()
        else if (k === Qt.Key_Backtab) view.select(view.selected - 1)
        else if (k === Qt.Key_Tab) view.select(view.selected + ((e.modifiers & Qt.ShiftModifier) ? -1 : 1))
        else if (k >= Qt.Key_1 && k <= Qt.Key_9) view.go(k - Qt.Key_0)
        else used = false
        e.accepted = used
    }

    // ---- scene ----
    Rectangle {                                // scrim (sandbox .sw-scrim: bg at 55 %)
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
        opacity: OM.phase(view.clock, 0, 220)
    }
    MouseArea {
        anchors.fill: parent
        enabled: view.open
        onClicked: view.closeRequested()
        onWheel: w => {
            const d = w.angleDelta.y || w.angleDelta.x
            if (d) view.select(view.selected + (d < 0 ? 1 : -1))
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: 22
        OverviewStage {
            id: stage
            anchors.horizontalCenter: parent.horizontalCenter
            width: view.stageW
            host: view
            reveal: OM.phase(view.clock, 0, 220)
            dropHover: view.stageDrop
        }
        Item {
            id: strip
            anchors.horizontalCenter: parent.horizontalCenter
            width: view.slotList.length * (view.thumbW + 12) + 0
            height: (thumbRep.count ? thumbRep.itemAt(0).height : 80) + 12
            SelectionBracket {
                id: bracket
                height: strip.height
                live: view.live && view.shown
                opacity: OM.phase(view.clock, 0, 220)
            }
            Repeater {
                id: thumbRep
                model: view.slotList
                OverviewThumb {
                    required property var modelData
                    slot: modelData
                    x: view.thumbX(index)
                    y: 6
                    host: view
                    reveal: OM.phase(view.clock, index * 30, 220)
                }
            }
        }
        Row {                                   // hint row (sandbox .sw-hint)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18
            opacity: 0.8 * OM.phase(view.clock, 100, 220)
            Repeater {
                model: [["←→", qsTr("select")], ["⇧←→", qsTr("carry window")], [qsTr("drag"), qsTr("move between")],
                        ["↵", qsTr("go")], [qsTr("esc"), ""]]
                Row {
                    id: hintItem
                    required property var modelData
                    spacing: 5
                    Text { text: hintItem.modelData[0]; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm }
                    Text { text: hintItem.modelData[1]; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm }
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
