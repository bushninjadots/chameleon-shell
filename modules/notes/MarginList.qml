pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// MarginList — the Notes Margin's list (NotesList's slim cousin, no tabs). Three modes: "search" (field has text:
// NotesLogic.searchItems over every item, done last), "day" (a day picked in MarginWeek: that day's notes.json items
// and time.json lines), "today" (sections TO-DO then SCRATCH from NotesLogic.marginRows). A to-do or line ticked while
// the Margin is open stays in the today view, struck, until it closes. Keys act only while the list has focus
// (NotesMargin.enter → enter()): Up/Down (Ctrl+K/J) move, Up on the first row or Esc → backToField, Space ticks, P pins,
// Delete removes, Enter opens the item in the full view (openItem). Selection is by id. visRowYs / visSelIdx give the
// visible rows' centres (this item's coordinates) and the selection among them, for the ink's tendril.
// An item that becomes done while the list is shown gets its strike drawn in (scale on X from the left, Theme.animMs);
// done items already done at open, and every strike under reduced motion, are static.
FocusScope {
    id: root
    required property string today          // "yyyy-MM-dd" (NotesMargin.todayKey, refreshed at midnight)
    property string day: ""                   // the picked day ("" = today's view)
    property string query: ""                 // the field's text
    property string selectedId: ""
    property var ticked: ({})                 // ids ticked done while open: still shown in the today view, struck
    readonly property int rowH: 34
    readonly property int headH: 24
    readonly property string mode: query.trim() !== "" ? "search" : day !== "" ? "day" : "today"
    // entries: { head } section labels and item rows (a copy of the item + sec, struck, at = entry index, top = y)
    readonly property var rows: build(mode, NotesService.items, today, day, query, ticked)
    readonly property var items: rows.filter(r => !r.head)
    readonly property int curIdx: items.findIndex(r => r.id === selectedId)
    readonly property bool listFocused: list.activeFocus
    readonly property bool canOpen: curIdx >= 0 && !items[curIdx].time   // a notes.json row (time.json lines don't open)
    readonly property var visRows: {
        const top = list.contentY, h = list.height
        return items.filter(r => r.top + rowH > top && r.top < top + h)
    }
    readonly property var visRowYs: visRows.map(r => r.top - list.contentY + rowH / 2)
    readonly property int visSelIdx: Math.max(0, visRows.findIndex(r => r.id === selectedId))
    readonly property bool shown: visible && !!Window.window && Window.window.visible
    property var strikeIds: ({})              // ids whose strike is being drawn in (strikeT); rows rebuild, so it lives here
    property real strikeT: 1
    property var _wasDone: ({})

    signal openItem(string id)
    signal backToField()
    signal typeToField(string text)          // a printable key the list does not use: NotesMargin inserts it at the field's cursor

    function build(m, all, today, day, query, ticked) {
        const out = []
        let y = 0
        const head = t => { out.push({ head: t }); y += headH }
        const add = (n, sec, extra) => { out.push(Object.assign({}, n, { sec: sec, at: out.length, top: y }, extra || {})); y += rowH }
        if (m === "search") {
            const hits = N.searchItems(all, query)
            head(qsTr("%1 FOUND").arg(String(hits.length).padStart(2, "0")))
            hits.forEach(n => add(n, "search"))
        } else if (m === "day") {
            const timed = TimeService.notesFor(day).map(n => ({ id: n.id, kind: "dated", text: n.text, day: n.day, remindAt: n.remindAt || 0, time: true }))
            const list = NotesService.onDay(day).concat(timed)
            if (list.length) head(N.dayLabel(day))
            list.forEach(n => add(n, "day"))
        } else {
            const shown = all.map(n => n.done && ticked[n.id] ? Object.assign({}, n, { done: false, struck: true }) : n)
            const r = N.marginRows(shown, today)
            if (r.todos.length) head(qsTr("TO-DO"))
            r.todos.forEach(n => add(n, "todo"))
            if (r.scratch.length) head(qsTr("SCRATCH"))
            r.scratch.forEach(n => add(n, "scratch"))
        }
        return out
    }
    function select(i) {
        const r = items
        if (!r.length) { selectedId = ""; return }
        i = Math.max(0, Math.min(r.length - 1, i))
        selectedId = r[i].id
        list.positionViewAtIndex(r[i].at, ListView.Contain)
    }
    function enter() { if (!items.length) return false; if (curIdx < 0) select(0); list.forceActiveFocus(); return true }
    function current() { return curIdx >= 0 ? items[curIdx] : null }
    function tick(n) {
        if (!n || !NotesService.toggleDone(n.id)) return
        const t = Object.assign({}, ticked)
        if (n.done || n.struck) delete t[n.id]; else t[n.id] = true
        ticked = t
    }
    function removeCurrent() {
        const n = current()
        if (!n) return
        const next = items[curIdx + 1] || items[curIdx - 1]
        if (n.time) TimeService.removeNote(n.id)
        else if (!NotesService.remove(n.id)) return
        selectedId = next ? next.id : ""
    }
    // -> true when handled (the caller accepts the event); Ctrl+E and the rest bubble to NotesMargin
    function listKey(e) {
        const ctrl = e.modifiers & Qt.ControlModifier
        const n = current()
        if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_K)) { if (curIdx <= 0) backToField(); else select(curIdx - 1) }
        else if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_J)) select(curIdx + 1)
        else if (e.key === Qt.Key_Escape) backToField()
        else if (e.key === Qt.Key_Space && !ctrl) { if (n && !n.time && (n.kind === "todo" || n.kind === "scratch")) tick(n) }
        else if (e.key === Qt.Key_P && !ctrl) { if (n && !n.time) NotesService.togglePin(n.id) }
        else if (e.key === Qt.Key_Delete) removeCurrent()
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (n && !n.time) openItem(n.id) }
        else if (e.text !== "" && e.text.charCodeAt(0) >= 32 && e.text.charCodeAt(0) !== 127 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier))) { backToField(); typeToField(e.text) }
        else return false
        return true
    }
    // ids done now that were open at the last change: their strikes draw in (none hidden, none under reduced motion)
    function noteDone(all) {
        const was = _wasDone, now = {}, fresh = {}
        let any = false
        all.forEach(n => { now[n.id] = !!n.done; if (n.done && was[n.id] === false) { fresh[n.id] = true; any = true } })
        _wasDone = now
        if (!any || !shown || Theme.reducedMotion) return
        strikeIds = fresh
        strikeAnim.restart()
    }
    Connections { target: NotesService; function onItemsChanged() { root.noteDone(NotesService.items) } }
    Component.onCompleted: noteDone(NotesService.items)
    NumberAnimation { id: strikeAnim; target: root; property: "strikeT"; from: 0; to: 1; duration: Theme.animMs(320); easing.type: Easing.OutCubic }

    // a new model (a tick, a pin, a save) resets the ListView to the top: put the selected row back in view
    function keepSelection() { if (curIdx >= 0) list.positionViewAtIndex(items[curIdx].at, ListView.Contain) }
    onRowsChanged: Qt.callLater(keepSelection)
    onModeChanged: { selectedId = ""; list.positionViewAtBeginning() }
    onQueryChanged: if (mode === "search") { selectedId = ""; list.positionViewAtBeginning() }   // the best match leads
    onDayChanged: if (mode === "day") { selectedId = ""; list.positionViewAtBeginning() }

    LauncherLabel {
        visible: root.items.length === 0
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: root.mode === "search" ? root.headH + 18 : 18 }
        width: parent.width - 24
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: root.mode === "search" ? qsTr("NO MATCH · ⏎ SAVES IT") : root.mode === "day" ? qsTr("NOTHING ON THIS DAY · @FRI DATES A LINE") : qsTr("NOTHING OPEN · TYPE AND ⏎")
        color: Theme.hudMuted
        font.pixelSize: Theme.sizeRead
    }

    ListView {
        id: list
        anchors.fill: parent
        clip: true
        focus: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.rows
        Accessible.role: Accessible.List
        Accessible.name: qsTr("Margin notes")
        Keys.onPressed: e => { if (root.listKey(e)) e.accepted = true }

        delegate: Item {
            id: row
            required property var modelData
            readonly property bool isHead: !!modelData.head
            readonly property bool selected: !isHead && modelData.id === root.selectedId
            readonly property bool done: !!modelData.done || !!modelData.struck
            readonly property color mark: root.listFocused ? Theme.signal : Theme.hudMuted
            readonly property string when: isHead ? ""
                : root.mode === "day" ? (modelData.remindAt > 0 ? Qt.formatTime(new Date(modelData.remindAt), "HH:mm") : "")
                : modelData.day ? (modelData.day === root.today ? qsTr("TODAY") : N.dayLabel(modelData.day).split(" ").slice(0, 2).join(" ")) + (modelData.remindAt > 0 ? " " + Qt.formatTime(new Date(modelData.remindAt), "HH:mm") : "")
                : ""
            width: list.width
            height: isHead ? root.headH : root.rowH
            opacity: modelData.sec === "scratch" && !selected ? 0.62 : 1   // the scratch lines sit faint below the to-dos
            Accessible.role: isHead ? Accessible.StaticText : Accessible.ListItem
            Accessible.name: isHead ? modelData.head : (modelData.kind === "todo" ? (done ? qsTr("done: ") : qsTr("to do: ")) : "") + modelData.text
            Accessible.selected: selected

            LauncherLabel {
                visible: row.isHead
                anchors { left: parent.left; leftMargin: 4; bottom: parent.bottom; bottomMargin: 4 }
                text: row.modelData.head || ""
                color: Theme.hudMuted
                font.pixelSize: Theme.sizeXs
            }

            Item {
                visible: !row.isHead
                anchors.fill: parent

                Item { visible: row.selected; x: 0; y: 5; width: 5; height: parent.height - 10; Rectangle { width: 5; height: 1.5; color: row.mark } Rectangle { width: 1.5; height: parent.height; color: row.mark } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: row.mark } }
                Item { visible: row.selected; x: parent.width - 5; y: 5; width: 5; height: parent.height - 10; Rectangle { width: 5; height: 1.5; color: row.mark } Rectangle { x: parent.width - 1.5; width: 1.5; height: parent.height; color: row.mark } Rectangle { y: parent.height - 1.5; width: 5; height: 1.5; color: row.mark } }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.selectedId = row.modelData.id; list.forceActiveFocus() }
                    onDoubleClicked: if (!row.modelData.time) root.openItem(row.modelData.id)
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    spacing: 8
                    LauncherLabel {   // to-do box (done = nominal), a ticked line, or the kind's mark
                        Layout.preferredWidth: 20
                        text: row.modelData.kind === "todo" ? (row.done ? "[x]" : "[ ]") : row.done ? "x" : row.modelData.kind === "note" ? "¶" : row.modelData.time ? "@" : "·"
                        color: row.done ? Theme.nominal : row.selected ? Theme.text : Theme.hudMuted
                        font.pixelSize: Theme.sizeRead
                    }
                    Text {
                        id: label
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        text: row.modelData.text || ""
                        color: row.selected && !row.done ? Theme.text : Theme.hudMuted
                        font { family: Theme.font; pixelSize: Theme.sizeLg; weight: row.selected ? Font.DemiBold : Font.Normal }
                        elide: Text.ElideRight
                        Rectangle {   // the ink strike across a done item, drawn in from the left when it just became done
                            id: strike
                            visible: row.done
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(label.width, label.contentWidth) + 4
                            x: -2
                            height: 1.5
                            radius: 0.75
                            color: Theme.text
                            opacity: 0.7
                            transform: Scale { xScale: root.strikeIds[row.modelData.id] ? root.strikeT : 1 }   // origin: the left end
                        }
                    }
                    LauncherLabel { visible: !!row.modelData.pinned; text: qsTr("PIN"); color: Theme.hudMuted; font.pixelSize: Theme.sizeXs }
                    LauncherLabel { visible: row.when !== ""; text: row.when; color: Theme.hudMuted; font.pixelSize: Theme.sizeXs }
                }
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline; opacity: 0.35 }
            }
        }
    }
}
