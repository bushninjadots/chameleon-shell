pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N
import "../../services/notes/NotesRepeat.js" as R

// SideTodoList — the Notes Side's to-do list (NotesSide hosts it): the open to-dos newest first (NotesLogic.todoRows),
// then a collapsed "N done today" row that expands on click / Space. Ticking (click or Space) draws a short ink strike
// across the text, then the to-do moves into the done row (the tick is saved at once; only the row lingers for the
// strike, then bursts into ink grains as it folds into the done row; reduced motion: no strike, no grains, it moves at
// once). A to-do just added shows its text once its ink cloud has flown in from the field (arrive, ≤ 400 ms). Ticking a
// done one brings it back. Ticking a repeating to-do strikes it the same way, then it stays with its next date, and an
// undo line ("NEXT · SAT 12 DEC 09:00 · CTRL+Z UNDO", 5 s; Ctrl+Z or a click) takes it back. Keys act while the list has
// focus (NotesSide.enterList): Up/Down move (Up on the first row → backToField), Space/Enter tick or fold the done row,
// Delete removes the selected to-do, Tab → the scratch, Shift+Tab → the field, a printable key types into the field.
// Esc and Ctrl+E bubble to NotesSide. Theme.signal marks the selection only; Theme.nominal marks done.
FocusScope {
    id: root
    property string today: TimeService.dayKey(new Date())   // "yyyy-MM-dd": which ticks count as "done today", and TODAY labels
    property string selectedId: ""
    property bool doneOpen: false
    property var leaving: ({})                // the id just ticked: still in the open list, struck, until the strike ends
    property real strikeT: 1
    property int lastIdx: -1
    property SideInk ink: null                // the frame's ink layer (SideInk): add-flight and tick burst; null = none
    property var winTag: null                 // N.cleanSrc of the window the panel sits beside: its to-dos come first
    property string arriving: ""              // the to-do just added: its text hidden while its ink cloud flies in
    property var advanced: null               // { id, text }: the repeating to-do just moved on, its undo offer (~5 s)
    readonly property int rowH: 38
    readonly property double todayNoon: { const p = today.split("-").map(Number); return new Date(p[0], p[1] - 1, p[2], 12).getTime() }
    readonly property var groups: N.todoRows(NotesService.items.map(n => root.leaving[n.id] && (n.done || n.repeat) ? Object.assign({}, n, { done: false, leaving: true }) : n), todayNoon)
    readonly property var rows: build(groups, doneOpen, winTag)
    readonly property var picks: rows.filter(r => !r.empty)
    readonly property int curIdx: picks.findIndex(r => r.id === selectedId)
    readonly property bool listFocused: list.activeFocus
    property alias view: list
    readonly property bool shown: visible && !!Window.window && Window.window.visible

    signal backToField()
    signal toScratch()
    signal typeToField(string text)

    function build(d, expanded, win) {
        const out = N.windowFirst(d.open, win).map(n => Object.assign({}, n, { done: false }))
        if (!out.length) out.push({ id: "__empty", empty: true })
        if (d.doneToday.length) out.push({ id: "__done", head: true, count: d.doneToday.length })
        if (expanded) d.doneToday.forEach(n => out.push(Object.assign({}, n, { done: true })))
        return out
    }
    function select(i) {
        const p = picks
        if (!p.length) { selectedId = ""; lastIdx = -1; return }
        i = Math.max(0, Math.min(p.length - 1, i))
        selectedId = p[i].id
        lastIdx = i
        list.positionViewAtIndex(rows.indexOf(p[i]), ListView.Contain)
    }
    function enter() { if (!picks.length) return false; if (curIdx < 0) select(0); list.forceActiveFocus(); return true }
    function current() { return curIdx >= 0 ? picks[curIdx] : null }
    function tick(n) {
        if (!n || n.empty) return
        if (n.head) { doneOpen = !doneOpen; return }
        if (!NotesService.toggleDone(n.id)) return                  // a repeat's 2nd tick within 5 s is refused: no skip
        if (n.done || n.leaving) { finishStrike(); return }          // unticked: back in the open list
        const m = NotesService.items.find(x => x.id === n.id)
        if (m && m.repeat && !m.done) offerUndo(m)
        if (!shown || Theme.reducedMotion) return                  // it moves into the done row at once
        leaving = ({ [n.id]: true })
        strikeAnim.restart()
    }
    // the to-do just added (id) flies in from the field as an ink cloud of the text typed there (from: where it was drawn,
    // in ink coordinates); its row shows its text once the cloud lands (≤ 400 ms). No ink (closed, reduced motion): at once.
    // rows is a fresh JS array on every change, so the ListView has just rebuilt its delegates: forceLayout makes the new
    // row's delegate now (a ListModel would keep delegates and need another way to find the row).
    function arrive(id, from, font, typed) {
        const i = rows.findIndex(r => r.id === id), n = NotesService.items.find(x => x.id === id)
        if (!ink || !ink.live || i < 0 || !n) return
        arriving = id                         // before the row is laid out: it is made with its text hidden
        list.positionViewAtIndex(i, ListView.Contain)
        list.forceLayout()
        const d = list.itemAtIndex(i)
        if (!d) { arriving = ""; return }
        const to = d.textItem.mapToItem(ink, 0, d.textItem.height / 2)
        ink.flight(from, typed || n.text, font, to.x - from.x, to.y - (from.y + from.h / 2))
        arriveTimer.restart()
    }
    // after the strike: the ticked row bursts into grains as it folds into "N done today"
    function burstLeaving() {
        const id = Object.keys(leaving)[0], i = id ? rows.findIndex(r => r.id === id) : -1, d = i >= 0 ? list.itemAtIndex(i) : null
        if (!ink || !d) return
        const t = d.textItem, w = Math.max(24, Math.min(t.width, t.contentWidth)), p = t.mapToItem(ink, 0, 0)
        ink.burst({ x: p.x, y: p.y, w: w, h: t.height }, Math.round(Math.min(96, Math.max(32, w * 0.32))))
    }
    function offerUndo(m) {
        const at = N.dayLabel(m.day) + (m.remindAt > 0 ? " " + Qt.formatTime(new Date(m.remindAt), "HH:mm") : "")
        advanced = { id: m.id, text: qsTr("NEXT · %1 · CTRL+Z UNDO").arg(at) }
        undoTimer.restart()
    }
    function undoAdvance() {
        if (!advanced) return
        if (NotesService.undoAdvance(advanced.id)) finishStrike()
        advanced = null
        undoTimer.stop()
    }
    function finishStrike() { strikeAnim.stop(); strikeT = 1; leaving = ({}) }
    function removeCurrent() {
        const n = current()
        if (!n || n.head || !NotesService.remove(n.id)) return
        if (leaving[n.id]) finishStrike()
    }
    // the selected row went (moved into the done row, removed): the selection stays at the same place
    function keepSelection() {
        if (selectedId === "") return
        if (curIdx < 0) select(lastIdx)
        else { lastIdx = curIdx; list.positionViewAtIndex(rows.indexOf(picks[curIdx]), ListView.Contain) }
    }
    onRowsChanged: Qt.callLater(keepSelection)
    onShownChanged: if (!shown) { finishStrike(); arriving = ""; advanced = null }

    // -> true when handled (the caller accepts the event)
    function listKey(e) {
        const ctrl = e.modifiers & (Qt.ControlModifier | Qt.AltModifier)
        if (e.key === Qt.Key_Up) { if (curIdx <= 0) backToField(); else select(curIdx - 1) }
        else if (e.key === Qt.Key_Down) select(curIdx + 1)
        else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier) && advanced) undoAdvance()
        else if ((e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !ctrl) tick(current())
        else if (e.key === Qt.Key_Delete) removeCurrent()
        else if (e.key === Qt.Key_Tab) toScratch()
        else if (e.key === Qt.Key_Backtab) backToField()
        else if (e.text !== "" && e.text.charCodeAt(0) >= 32 && e.text.charCodeAt(0) !== 127 && !ctrl) { backToField(); typeToField(e.text) }
        else return false
        return true
    }

    SequentialAnimation {
        id: strikeAnim
        NumberAnimation { target: root; property: "strikeT"; from: 0; to: 1; duration: Theme.animMs(260); easing.type: Easing.OutCubic }
        PauseAnimation { duration: Theme.animMs(220) }
        ScriptAction { script: { root.burstLeaving(); root.leaving = ({}) } }
    }
    Timer { id: undoTimer; interval: R.ADVANCE_MS; onTriggered: root.advanced = null }
    Timer { id: arriveTimer; interval: Math.min(400, Theme.animMs(360)); onTriggered: root.arriving = "" }

    LauncherLabel {   // the undo offer of an advance: Ctrl+Z, or a click
        id: undoLine
        visible: root.advanced !== null
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 6 }
        text: root.advanced ? root.advanced.text : ""
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeSm
        elide: Text.ElideRight
        Accessible.role: Accessible.Button
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.undoAdvance() }
    }
    ListView {
        id: list
        anchors { fill: parent; topMargin: undoLine.visible ? undoLine.height + 4 : 0 }
        clip: true
        focus: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.rows
        Accessible.role: Accessible.List
        Accessible.name: qsTr("To-dos")
        Keys.onPressed: e => { if (root.listKey(e)) e.accepted = true }

        delegate: Item {
            id: row
            required property var modelData
            property alias textItem: label
            property alias tagItem: tag
            readonly property bool selected: root.listFocused && !modelData.empty && modelData.id === root.selectedId
            readonly property bool done: !!modelData.done || !!modelData.leaving
            readonly property string when: ((!modelData.day ? ""
                : (modelData.day === root.today ? qsTr("TODAY") : N.dayLabel(modelData.day).split(" ").slice(0, 2).join(" "))
                  + (modelData.remindAt > 0 ? " " + Qt.formatTime(new Date(modelData.remindAt), "HH:mm") : ""))
                  + " " + R.repeatLabel(modelData.repeat)).trim()   // "↻ DAILY": a repeating to-do
            width: list.width
            height: root.rowH + (tag.visible ? 14 : 0)
            Accessible.role: modelData.empty ? Accessible.StaticText : Accessible.ListItem
            Accessible.name: modelData.empty ? qsTr("Nothing to do") : modelData.head ? qsTr("%1 done today").arg(modelData.count)
                : (done ? qsTr("done: %1") : qsTr("to do: %1")).arg(modelData.text)
            Accessible.selected: selected

            Rectangle {   // the selection marker
                visible: row.selected
                width: 3; height: parent.height - 12; y: 6
                color: Theme.signal
                Accessible.ignored: true
            }
            MouseArea {
                anchors.fill: parent
                enabled: !row.modelData.empty
                cursorShape: Qt.PointingHandCursor
                onClicked: { list.forceActiveFocus(); root.selectedId = row.modelData.id; root.lastIdx = root.curIdx; root.tick(row.modelData) }   // Space / Delete then act here
            }
            LauncherLabel {
                visible: !!row.modelData.empty
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: qsTr("Nothing to do")
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeMd
                font.weight: Font.Normal
            }
            LauncherLabel {
                visible: !!row.modelData.head
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: (root.doneOpen ? "▾ " : "▸ ") + qsTr("%1 done today").arg(row.modelData.count || 0)
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeMd
            }
            RowLayout {
                visible: !row.modelData.empty && !row.modelData.head
                anchors { fill: parent; leftMargin: 12; rightMargin: 6 }
                spacing: 10
                LauncherLabel {
                    text: row.done ? "[x]" : "[ ]"
                    color: row.done ? Theme.nominal : Theme.text
                    font.pixelSize: Theme.sizeLg
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        id: label
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        text: row.modelData.text || ""
                        color: row.modelData.done ? Theme.textSecondary : Theme.text
                        font { family: Theme.font; pixelSize: Theme.sizeLg; weight: row.selected ? Font.DemiBold : Font.Normal }
                        elide: Text.ElideRight
                        opacity: row.modelData.id === root.arriving ? 0 : 1   // its ink cloud is still flying in
                        Rectangle {   // the ink strike: drawn in from the left on a fresh tick, static on done rows
                            visible: row.done
                            anchors.verticalCenter: parent.verticalCenter
                            x: -2
                            width: Math.min(label.width, label.contentWidth) + 4
                            height: 2
                            color: Theme.text
                            transform: Scale { xScale: row.modelData.leaving ? root.strikeT : 1 }
                            Accessible.ignored: true
                        }
                    }
                    SideTag { id: tag; Layout.fillWidth: true; src: row.modelData.src || null }   // the window it was taken on
                }
                LauncherLabel {
                    visible: row.when !== ""
                    text: row.when
                    color: Theme.textSecondary
                    font.pixelSize: Theme.sizeSm
                    font.weight: Font.Normal
                }
            }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline; Accessible.ignored: true }
        }
    }
}
