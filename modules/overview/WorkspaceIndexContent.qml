pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "WsIndexMath.js" as WM

// WorkspaceIndexContent — the typographic workspace index (pen.dev sandbox wsindex.js, layout.switcherStyle = "index"),
// a plain Item so a PanelWindow can host it and the offscreen check can mount it. A left-aligned index of workspaces
// over a scrim, a spring cursor on the selected row, windows that can be carried between rows. ↑↓ / Tab / wheel /
// hover select, Shift+↑↓ carries the focused window, drag a window onto another row, Enter or a click goes, 1-9 jump,
// Esc or a click on the scrim closes. It never calls Hypr itself: the host wires the signals to the compositor.
Item {
    id: view
    property bool open: false
    property bool live: true                   // host visible: no frame work otherwise
    property var workspaceIds: []              // ids of the workspaces that exist
    property var clients: []                   // Hypr.clients
    property int activeId: -1
    property string focusedAddress: ""
    signal closeRequested()
    signal goWorkspace(int id)
    signal focusWindow(string addr)
    signal moveWindow(string addr, int ws)

    // ---- rows ----
    readonly property string idKey: WM.rowIds(view.workspaceIds.concat([view.activeId])).join(",")
    readonly property var ids: view.idKey.split(",").map(Number)
    readonly property var rowList: WM.rows(view.ids, view.clients, view.focusedAddress)
    property int selected: 0
    property string dragAddr: ""
    property int dropWs: -1
    property var drag: null

    // ---- metrics (sandbox clamps against a 1920 x 1080 desktop) ----
    function clamp(lo, v, hi) { return Math.max(lo, Math.min(hi, v)) }
    readonly property real colMargin: view.clamp(26, view.width * 0.07, 130)
    readonly property real gap: view.clamp(12, view.width * 0.016, 24)
    readonly property real padV: view.clamp(6, view.height * 0.009, 14)
    readonly property real numeralPx: Math.round(Math.max(Theme.sizeXl * 1.4, Math.min(view.clamp(30, view.width * 0.036, 56),
        ((view.height * 0.72 - 90) / Math.max(1, view.ids.length) - 2 * view.padV) / 0.75)))
    TextMetrics { id: digits; text: "00"; font.family: Theme.fontDisplay; font.pixelSize: view.numeralPx; font.features: Theme.fontFeatures }
    TextMetrics { id: nameM; text: "SCRATCH"; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold; font.letterSpacing: 0.2 * Theme.sizeMd }

    // ---- open clock in design ms: scrim + column 0..220, row i starts at i * 30, cursor at 120, hints at 140 ----
    property real clock: 0
    readonly property real clockEnd: 220 + Math.max(30 * view.ids.length, 140)
    readonly property bool shown: view.open || view.clock > 0
    NumberAnimation { id: clockAnim; target: view; property: "clock" }
    function runClock(to) {
        clockAnim.stop()
        const ms = Theme.animMs(Math.abs(to - view.clock))
        if (ms <= 0) { view.clock = to; return }
        clockAnim.to = to; clockAnim.duration = ms; clockAnim.start()
    }

    function select(i, snap) {
        const n = view.ids.length
        if (!n) return
        view.selected = WM.wrap(i, n)
        const it = rowRep.itemAt(view.selected)
        if (!it) return
        if (snap === true) { cy.snap(it.y); ch.snap(it.height) } else { cy.set(it.y); ch.set(it.height) }
        if (view.open && !it.activeFocus) it.forceActiveFocus()
    }
    function rowItem(i) { return rowRep.itemAt(i) }
    function go(id) { if (id > 0) view.goWorkspace(id) }
    function hoverRow(i) { if (!view.drag && i !== view.selected) view.select(i) }
    function carry(d) {                         // Shift+arrow: take the focused window along
        const n = view.ids.length
        if (!view.focusedAddress || !n) return
        const i = WM.wrap(view.selected + d, n)
        view.moveWindow(view.focusedAddress, view.ids[i])
        view.select(i)
    }

    // ---- carrying a window between rows (sandbox pointerdown / pointermove / pointerup) ----
    function rowAt(x, y) {
        for (let i = 0; i < rowRep.count; i++) {
            const r = rowRep.itemAt(i)
            if (!r) continue
            const p = r.mapToItem(view, 0, 0)
            if (x >= p.x - 18 && x <= p.x + r.width && y >= p.y && y <= p.y + r.height) return r
        }
        return null
    }
    function grab(w, src, x, y, fromWs) {
        const p = src.mapToItem(view, 0, 0)
        view.drag = { win: w, from: fromWs, x0: x, y0: y, ox: x - p.x, oy: y - p.y, moved: false, target: -1 }
    }
    function dragTo(x, y) {
        const d = view.drag
        if (!d) return
        if (!d.moved) {
            if (Math.hypot(x - d.x0, y - d.y0) < 5) return
            d.moved = true
            view.dragAddr = d.win.addr
            ghost.win = d.win
            gx.snap(x - d.ox); gy.snap(y - d.oy)
        }
        gx.set(x - d.ox); gy.set(y - d.oy)
        const r = view.rowAt(x, y)
        d.target = r ? r.entry.id : -1
        view.dropWs = r && r.entry.id !== d.from ? r.entry.id : -1
    }
    function release() {
        const d = view.drag
        view.cancelDrag()
        if (!d) return
        if (!d.moved) { view.focusWindow(d.win.addr); return }   // a click focuses the window
        if (d.target > 0 && d.target !== d.from) {
            view.moveWindow(d.win.addr, d.target)
            view.select(view.ids.indexOf(d.target))
        }
    }
    function cancelDrag() { view.drag = null; view.dragAddr = ""; view.dropWs = -1 }

    onOpenChanged: {
        view.cancelDrag()
        if (view.open) {
            view.select(Math.max(0, view.ids.indexOf(view.activeId)), true)
            view.runClock(view.clockEnd)
        } else view.runClock(0)
    }
    onIdKeyChanged: if (view.shown) Qt.callLater(() => view.select(Math.min(view.selected, view.ids.length - 1), true))
    onHeightChanged: if (view.shown) Qt.callLater(() => view.select(view.selected, true))
    Component.onCompleted: if (view.open) { view.clock = view.clockEnd; Qt.callLater(() => view.select(Math.max(0, view.ids.indexOf(view.activeId)), true)) }

    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Workspace index")
    Keys.onPressed: e => {
        const k = e.key
        let used = true
        if (k === Qt.Key_Down || k === Qt.Key_Up || k === Qt.Key_Right || k === Qt.Key_Left) {
            const d = k === Qt.Key_Down || k === Qt.Key_Right ? 1 : -1
            if (e.modifiers & Qt.ShiftModifier) view.carry(d)
            else view.select(view.selected + d)
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) view.go(view.ids[view.selected])
        else if (k === Qt.Key_Escape) view.closeRequested()
        else if (k === Qt.Key_Backtab) view.select(view.selected - 1)
        else if (k === Qt.Key_Tab) view.select(view.selected + ((e.modifiers & Qt.ShiftModifier) ? -1 : 1))
        else if (k >= Qt.Key_1 && k <= Qt.Key_9 && view.ids.indexOf(k - Qt.Key_0) >= 0) view.go(k - Qt.Key_0)
        else used = false
        e.accepted = used
    }

    // ---- scene ----
    Rectangle {                                // .wsx-scrim: bg at 74 %
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.74)
        opacity: WM.phase(view.clock, 0, 220)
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
    Column {                                   // .wsx-col
        id: col
        x: view.colMargin
        width: Math.max(0, view.width - view.colMargin * 2)
        anchors.verticalCenter: parent.verticalCenter
        opacity: WM.phase(view.clock, 0, 220)
        transform: Translate { x: -14 * (1 - WM.phase(view.clock, 0, 220)) }

        Item {                                 // .wsx-top
            width: col.width
            height: topLabel.implicitHeight + 12
            Text {
                id: topLabel
                text: qsTr("WORKSPACES")
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeRead
                font.letterSpacing: 0.24 * Theme.sizeRead
            }
            Rectangle {
                x: topLabel.implicitWidth + 14
                width: Math.max(0, parent.width - x - topCount.implicitWidth - 14)
                height: 1
                anchors.verticalCenter: topLabel.verticalCenter
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.13)
            }
            Text {
                id: topCount
                anchors.right: parent.right
                text: WM.pad2(view.ids.length)
                textFormat: Text.PlainText
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeRead
                font.letterSpacing: 0.24 * Theme.sizeRead
                font.features: Theme.fontFeatures
            }
        }
        Item {                                 // .wsx-rows
            width: col.width
            height: rows.height
            Column {
                id: rows
                width: parent.width
                Repeater {
                    id: rowRep
                    model: view.ids.length
                    WorkspaceIndexRow {
                        id: rowItem
                        width: rows.width
                        entry: view.rowList[index] || ({ id: index + 1, name: "", wins: [] })
                        selected: index === view.selected
                        dropTarget: view.dropWs > 0 && view.dropWs === entry.id
                        isNow: entry.id === view.activeId
                        reveal: WM.phase(view.clock, index * 30, 220)
                        numeralPx: view.numeralPx
                        numW: Math.ceil(digits.advanceWidth) + 2
                        nameW: Math.ceil(nameM.advanceWidth) + 8
                        gap: view.gap
                        padV: view.padV
                        digitH: Math.ceil(digits.tightBoundingRect.height)
                        dragAddr: view.dragAddr
                        space: view
                        onActiveFocusChanged: if (activeFocus && index !== view.selected) view.select(index)
                        onHovered: i => view.hoverRow(i)
                        onActivated: id => view.go(id)
                        onGrabbed: (w, src, x, y) => view.grab(w, src, x, y, rowItem.entry.id)
                        onDragged: (x, y) => view.dragTo(x, y)
                        onDropped: view.release()
                        onCancelled: view.cancelDrag()
                    }
                }
            }
            Rectangle {                        // .wsx-cursor — spring on y and height
                x: -18
                y: cy.value
                width: 2
                height: Math.max(0, ch.value)
                color: Theme.signal
                opacity: WM.phase(view.clock, 120, 220)
            }
        }
        WorkspaceIndexFoot {
            width: col.width
            topGap: view.clamp(14, view.height * 0.03, 34)
            opacity: 0.75 * WM.phase(view.clock, 140, 220)
        }
    }
    WorkspaceIndexGhost {
        id: ghost
        x: gx.value
        y: gy.value
        visible: view.dragAddr !== ""
    }

    SpringValue { id: cy; k: 1.5; enabled: view.live }
    SpringValue { id: ch; k: 1.5; enabled: view.live }
    SpringValue { id: gx; k: 1.6; enabled: view.live }
    SpringValue { id: gy; k: 1.6; enabled: view.live }
}
