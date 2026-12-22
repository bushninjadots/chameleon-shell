pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N
import "../../services/notes/NotesRepeat.js" as R

// NotesList — the stage's right column: tabs SCRATCH / NOTES / TO-DO / DAYS (with counts) over a ListView of
// NotesService items. Keys act only while the list has focus (spec "Stage focus"): Up/Down (Ctrl+K/J) move, Up on the
// first row or Esc hands focus back (backToField), Space ticks a to-do or scratch line, P pins, Delete removes,
// Enter opens a notes.json item in NotesEditor (openItem). The Days tab lists Ui.noteDay (or today, which the stage
// refreshes at midnight) from both stores; NotesDayRibbon picks the day. selectedId is the selection; rows follow it.
// Space on a repeating to-do moves it on (a 2nd Space within 5 s is ignored); AdvanceUndo offers it back above the
// rows for 5 s ("NEXT · … · CTRL+Z UNDO"): Ctrl+Z here (or in an empty field, NotesStage) or a click on it. The offer
// is dropped when that row is deleted, on a tab or day change, and while the editor hides the list.
FocusScope {
    id: root
    property string tab: "scratch"           // "scratch" | "note" | "todo" | "days"
    property string selectedId: ""
    readonly property int rowH: 40
    readonly property var tabs: [{ k: "scratch", t: qsTr("SCRATCH") }, { k: "note", t: qsTr("NOTES") }, { k: "todo", t: qsTr("TO-DO") }, { k: "days", t: qsTr("DAYS") }]
    required property string today           // "yyyy-MM-dd" (NotesStage.todayKey)
    readonly property string day: Ui.noteDay || today
    readonly property var rows: rowsFor(tab)
    readonly property int curIdx: rows.findIndex(r => r.id === selectedId)
    readonly property bool listFocused: list.activeFocus
    property alias advanceUndo: advanceUndo
    // the visible rows' centres (this item's coordinates) and the selection among them, for the ink's row targets
    readonly property int visStart: Math.max(0, Math.floor(list.contentY / rowH))
    readonly property int visCount: Math.max(0, Math.min(Math.floor(list.height / rowH), rows.length - visStart))
    readonly property var visRowYs: {
        const out = [], top = listHost.y + visStart * rowH - list.contentY
        for (let i = 0; i < visCount; i++) out.push(top + i * rowH + rowH / 2)
        return out
    }
    readonly property int visSelIdx: Math.max(0, Math.min(Math.max(0, visCount - 1), curIdx - visStart))

    property real _savedY: 0
    property bool _restoring: false

    signal openItem(string id)
    signal backToField()
    signal ribbonRequested()

    component RowBracket: Item {
        required property color mark
        property bool rightEdge: false
        x: rightEdge ? (parent.width - 5) : 0
        y: 5; width: 5; height: parent.height - 10
        Rectangle { width: 5; height: 1.5; color: parent.mark }
        Rectangle { x: parent.rightEdge ? (parent.width - 1.5) : 0; width: 1.5; height: parent.height; color: parent.mark }
        Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: parent.mark }
    }

    function rowsFor(t) {
        if (t !== "days") return NotesService.ofKind(t)
        const timed = TimeService.notesFor(day).map(n => ({ id: n.id, kind: "dated", text: n.text, day: n.day, remindAt: n.remindAt || 0, time: true }))
        return NotesService.onDay(day).concat(timed)
    }
    function countFor(t) { return t === "todo" ? NotesService.openTodos : rowsFor(t).length }
    function select(i) {
        const r = rows
        if (!r.length) { selectedId = ""; return }
        i = Math.max(0, Math.min(r.length - 1, i))
        selectedId = r[i].id
        list.positionViewAtIndex(i, ListView.Contain)
    }
    function enter() { if (!rows.length) return; if (curIdx < 0) select(0); list.forceActiveFocus() }
    function cycleTab(d) {
        const i = tabs.findIndex(x => x.k === tab)
        tab = tabs[(i + d + tabs.length) % tabs.length].k
    }
    function flashCount(t) { const i = tabs.findIndex(x => x.k === t); if (i >= 0 && tabRep.itemAt(i)) tabRep.itemAt(i).flash() }
    function current() { return curIdx >= 0 ? rows[curIdx] : null }
    function tick(n) {   // Space: a to-do or scratch line; a repeating to-do moves on and its undo is offered
        if (!n || (n.kind !== "todo" && n.kind !== "scratch") || !NotesService.toggleDone(n.id) || n.done) return
        const m = NotesService.items.find(x => x.id === n.id)
        if (m && m.repeat && !m.done) advanceUndo.offer(m)
    }
    function removeCurrent() {
        const n = current()
        if (!n) return
        const next = rows[curIdx + 1] || rows[curIdx - 1]
        if (n.time) { if (!TimeService.removeNote(n.id)) return }
        else if (!NotesService.remove(n.id)) return
        if (advanceUndo.advanced && advanceUndo.advanced.id === n.id) advanceUndo.clear()
        selectedId = next ? next.id : ""
    }
    function reset() { const r = rowsFor(tab); selectedId = r.length ? r[0].id : ""; _savedY = 0; list.positionViewAtBeginning() }
    // preserve scroll offset across model rebuilds; only scroll into view if the selected row fell outside the viewport
    function keepSelection() {
        _restoring = true
        const maxY = Math.max(0, list.contentHeight - list.height)
        list.contentY = Math.max(0, Math.min(_savedY, maxY))
        if (curIdx >= 0) {
            const ry = curIdx * rowH
            if (ry < list.contentY || ry + rowH > list.contentY + list.height) list.positionViewAtIndex(curIdx, ListView.Contain)
        }
        _savedY = list.contentY
        _restoring = false
    }
    onRowsChanged: Qt.callLater(keepSelection)
    // the advance offer goes when Ctrl+Z could no longer mean that row (another tab or day, the editor open)
    onTabChanged: { advanceUndo.clear(); reset() }
    onDayChanged: { advanceUndo.clear(); if (tab === "days") reset() }
    onVisibleChanged: if (!visible) advanceUndo.clear()

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {   // tabs; Ctrl+Tab / Ctrl+Shift+Tab cycle them from anywhere on the stage
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                id: tabRep
                model: root.tabs
                Item {
                    id: tabItem
                    required property var modelData
                    readonly property bool on: root.tab === modelData.k
                    readonly property int cnt: root.countFor(modelData.k)
                    function flash() { flashAnim.restart() }
                    Layout.preferredWidth: tabRow.implicitWidth + 14
                    Layout.preferredHeight: 24
                    Accessible.role: Accessible.PageTab
                    Accessible.name: modelData.t + ", " + cnt
                    Accessible.onPressAction: root.tab = tabItem.modelData.k
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.corner(5)
                        color: tabItem.on ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72) : "transparent"
                    }
                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 4
                        LauncherLabel { text: tabItem.modelData.t; color: tabItem.on ? Theme.text : Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: tabItem.on ? Font.DemiBold : Font.Normal }
                        LauncherLabel {
                            id: countLbl
                            text: String(tabItem.cnt).padStart(2, "0")
                            color: tabItem.on ? Theme.text : Theme.textSecondary
                            font.pixelSize: Theme.sizeRead
                            OpacityAnimator { id: flashAnim; target: countLbl; from: 0.15; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
                        }
                    }
                    Rectangle { visible: tabItem.on; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 4; rightMargin: 4 } height: 2; radius: 1; color: root.listFocused ? Theme.signal : Theme.prismPrimary }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tab = tabItem.modelData.k }
                }
            }
            Item { Layout.fillWidth: true }
            LauncherLabel { visible: root.tab === "days"; text: N.dayLabel(root.day); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        }

        AdvanceUndo {   // the undo offer of a repeat advance: Ctrl+Z, or a click
            id: advanceUndo
            Layout.fillWidth: true
            Layout.leftMargin: 12
            font.pixelSize: Theme.sizeRead
        }

        Item {
            id: listHost
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            LauncherLabel {
                visible: root.rows.length === 0
                anchors.centerIn: parent
                text: root.tab === "days" ? qsTr("NOTHING ON THIS DAY · @FRI DATES A LINE") : qsTr("EMPTY · TYPE AND ⏎")
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeRead
            }

            ListView {
                id: list
                anchors.fill: parent
                clip: true
                focus: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.rows
                onContentYChanged: if (!root._restoring) root._savedY = contentY
                Accessible.role: Accessible.List
                Accessible.name: qsTr("Notes list")

                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier
                    const n = root.current()
                    if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_K)) { if (root.curIdx <= 0) root.backToField(); else root.select(root.curIdx - 1) }
                    else if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_J)) { if (root.curIdx >= root.rows.length - 1) root.ribbonRequested(); else root.select(root.curIdx + 1) }
                    else if (e.key === Qt.Key_Escape) root.backToField()
                    else if (e.key === Qt.Key_Space) root.tick(n)
                    else if (e.key === Qt.Key_Z && ctrl && root.advanceUndo.advanced) root.advanceUndo.undo()
                    else if (e.key === Qt.Key_P && !ctrl) { if (n && !n.time) NotesService.togglePin(n.id) }
                    else if (e.key === Qt.Key_Delete) root.removeCurrent()
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (n && !n.time) root.openItem(n.id) }
                    else return
                    e.accepted = true
                }

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.curIdx
                    readonly property bool done: !!modelData.done
                    readonly property string when: ((modelData.day ? N.dayLabel(modelData.day) + (modelData.remindAt > 0 ? " " + Qt.formatTime(new Date(modelData.remindAt), "HH:mm") : "") : "") + " " + R.repeatLabel(modelData.repeat)).trim()
                    readonly property color mark: root.listFocused ? Theme.signal : Theme.textSecondary
                    width: list.width
                    height: root.rowH
                    Accessible.role: Accessible.ListItem
                    Accessible.name: (modelData.kind === "todo" ? (done ? qsTr("done: ") : qsTr("to do: ")) : "") + modelData.text
                    Accessible.selected: selected

                    NotesInkRow {
                        anchors.fill: parent
                        selected: row.selected
                        hovered: stageRowMa.containsMouse
                        focused: root.listFocused
                    }

                    MouseArea {
                        id: stageRowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.selectedId = row.modelData.id; list.forceActiveFocus() }
                        onDoubleClicked: if (!row.modelData.time) root.openItem(row.modelData.id)
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        spacing: 10
                        LauncherLabel {   // to-do box (done = nominal), a ticked scratch line, or the kind's mark
                            Layout.preferredWidth: 22
                            text: row.modelData.kind === "todo" ? (row.done ? "[x]" : "[ ]") : row.done ? "x" : row.modelData.kind === "note" ? "¶" : row.modelData.time ? "@" : "·"
                            color: row.done ? Theme.nominal : row.selected ? Theme.text : Theme.textSecondary
                            font.pixelSize: Theme.sizeRead
                        }
                        Text {
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                            text: row.modelData.text || ""
                            color: row.selected && !row.done ? Theme.text : Theme.textSecondary
                            font { family: Theme.font; pixelSize: Theme.sizeLg; weight: row.selected ? Font.DemiBold : Font.Normal; strikeout: row.done }
                            elide: Text.ElideRight
                        }
                        LauncherLabel { visible: !!row.modelData.pinned; text: qsTr("PIN"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        LauncherLabel { visible: row.when !== "" && root.tab !== "days"; text: row.when; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                        LauncherLabel { visible: root.tab === "days" && row.modelData.remindAt > 0; text: Qt.formatTime(new Date(row.modelData.remindAt), "HH:mm"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    }
                }
            }
        }
    }
}
