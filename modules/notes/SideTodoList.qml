pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// SideTodoList — the Notes Side's to-do list (NotesSide hosts it): the open to-dos newest first (NotesLogic.todoRows),
// then a collapsed "N done today" row that expands on click / Space. Ticking (click or Space) draws a short ink strike
// across the text, then the to-do moves into the done row (the tick is saved at once; only the row lingers for the
// strike; reduced motion: no strike, it moves at once). Ticking a done one brings it back. Keys act while the list has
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
    readonly property int rowH: 38
    readonly property double todayNoon: { const p = today.split("-").map(Number); return new Date(p[0], p[1] - 1, p[2], 12).getTime() }
    readonly property var groups: N.todoRows(NotesService.items.map(n => root.leaving[n.id] && n.done ? Object.assign({}, n, { done: false, leaving: true }) : n), todayNoon)
    readonly property var rows: build(groups, doneOpen)
    readonly property var picks: rows.filter(r => !r.empty)
    readonly property int curIdx: picks.findIndex(r => r.id === selectedId)
    readonly property bool listFocused: list.activeFocus
    property alias view: list
    readonly property bool shown: visible && !!Window.window && Window.window.visible

    signal backToField()
    signal toScratch()
    signal typeToField(string text)

    function build(d, expanded) {
        const out = d.open.map(n => Object.assign({}, n, { done: false }))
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
        if (!NotesService.toggleDone(n.id)) return
        if (n.done || n.leaving) { finishStrike(); return }          // unticked: back in the open list
        if (!shown || Theme.reducedMotion) return                  // it moves into the done row at once
        leaving = ({ [n.id]: true })
        strikeAnim.restart()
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
    onShownChanged: if (!shown) finishStrike()

    // -> true when handled (the caller accepts the event)
    function listKey(e) {
        const ctrl = e.modifiers & (Qt.ControlModifier | Qt.AltModifier)
        if (e.key === Qt.Key_Up) { if (curIdx <= 0) backToField(); else select(curIdx - 1) }
        else if (e.key === Qt.Key_Down) select(curIdx + 1)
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
        ScriptAction { script: root.leaving = ({}) }
    }

    ListView {
        id: list
        anchors.fill: parent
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
            readonly property bool selected: root.listFocused && !modelData.empty && modelData.id === root.selectedId
            readonly property bool done: !!modelData.done || !!modelData.leaving
            readonly property string when: !modelData.day ? ""
                : (modelData.day === root.today ? qsTr("TODAY") : N.dayLabel(modelData.day).split(" ").slice(0, 2).join(" "))
                  + (modelData.remindAt > 0 ? " " + Qt.formatTime(new Date(modelData.remindAt), "HH:mm") : "")
            width: list.width
            height: root.rowH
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
                Text {
                    id: label
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: row.modelData.text || ""
                    color: row.modelData.done ? Theme.textSecondary : Theme.text
                    font { family: Theme.font; pixelSize: Theme.sizeLg; weight: row.selected ? Font.DemiBold : Font.Normal }
                    elide: Text.ElideRight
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
