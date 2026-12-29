pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "../inkwell"
import "../../services/notes/NotesPhrase.js" as P

// NotesListPane — the list side of the page: the day, one line to write or search in, the five words (All, To do, Vault, Days,
// Scratch), the rows, and at the foot the way back from the last change. It scrolls plainly; rows only slide when one comes or goes.
// Keys: Down goes from the line into the rows, Up and Down move, Space ticks, Enter opens, Delete deletes; typing goes to the line.
FocusScope {
    id: pane
    required property var book
    required property color ink
    property bool wide: false
    property var keyFilter: null                 // (event) -> true when the page took the key
    property string openId: ""                   // the note open beside the list
    property string cur: ""                      // the row the keyboard is on
    property string awayKey: ""                  // a row whose words are still flying
    property alias field: field
    property alias pad: pad
    property alias list: list
    signal closeAsked()
    signal wideAsked()
    signal openAsked(string id)
    signal wrote(string id, var words)           // a line was kept; words: where it stood
    signal went(var words, bool far)             // a row's words leave: ticked, or deleted (far)

    readonly property bool scratching: pane.book.tab === "scratch" && !pane.book.finding

    function focusLine() { field.forceActiveFocus() }
    function setLine(text) { field.text = text; field.cursorPosition = field.length }
    function setTab(t) { pane.book.setTab(t); pane.changed() }
    function changed() {                         // another list: it only fades in
        pane.cur = ""
        list.positionViewAtBeginning()
        fade.restart()
        if (pane.scratching) { pad.forceActiveFocus(); pad.cursorPosition = pad.length } else field.forceActiveFocus()
    }
    function find(on) { if (pane.book.finding === on) return; pane.book.setFinding(on); field.text = ""; pane.changed() }
    function rowAt(key) { return list.itemAtIndex(pane.book.keys.indexOf(key)) }
    // the words of a row where they stand, for NotesFly; null when it isn't on screen
    function wordsOf(key) {
        const r = pane.rowAt(key)
        if (!r) return null
        const w = r.words, p = w.mapToItem(null, 0, 0), top = list.mapToItem(null, 0, 0).y
        if (p.y + w.implicitHeight < top || p.y > top + list.height) return null
        return { text: w.text, font: w.font, color: w.color, x: p.x, y: p.y, w: Math.min(w.width, w.contentWidth), h: w.implicitHeight, wrap: w.lineCount > 1, line: w.lineHeight }
    }
    function keep() {
        if (field.text.trim() === "") return
        const p = field.mapToItem(null, field.positionToRectangle(0).x, 0)
        const words = { text: field.text, font: field.font, color: field.color, x: p.x, y: p.y, w: Math.min(field.width, field.contentWidth), h: field.height }
        const tab = pane.book.tab, id = pane.book.write(field.text)
        if (pane.book.fault !== "") return       // the words stay: fix them or try again
        field.text = ""
        if (pane.book.tab !== tab) fade.restart()
        pane.wrote(id, words)
    }
    function show(key) { const i = pane.book.keys.indexOf(key); if (i >= 0) { list.forceLayout(); list.positionViewAtIndex(i, ListView.Contain) } }
    function select(key) {
        pane.cur = key
        if (key === "") { field.forceActiveFocus(); return }
        list.forceActiveFocus()
        if (pane.book.near(key, -1) === "") list.positionViewAtBeginning(); else pane.show(key)
    }
    function tick(key) {
        const words = pane.wordsOf(key), next = pane.after(key)
        if (!pane.book.tick(key)) return
        if (pane.book.tab !== "days" && !pane.book.finding) { if (words) pane.went(words, false); if (pane.cur === key) pane.select(next) }
    }
    function drop(key) {
        const words = pane.wordsOf(key), next = pane.after(key)
        if (!pane.book.drop(key)) return
        if (words) pane.went(words, true)
        if (pane.cur === key) pane.select(next)
    }
    function dropPlace(id) { const next = pane.after("p:" + id); if (pane.book.dropPlace(id)) pane.select(next) }
    function after(key) { return pane.book.near(key, 1) || pane.book.near(key, -1) }
    NumberAnimation { id: fade; target: rolls; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(160); easing.type: Easing.OutCubic }

    // ── the day ──
    NotesText { id: dow; role: "head"; text: Qt.formatDate(P.dateOf(pane.book.today), "dddd") }
    NotesText { id: date; role: "sub"; anchors { top: dow.bottom; topMargin: 2 } text: Qt.formatDate(P.dateOf(pane.book.today), "d MMMM") }
    Row {
        anchors { right: parent.right; rightMargin: -8; top: parent.top; topMargin: -2 }
        InkwellButton { icon: "lens"; label: pane.book.finding ? qsTr("Close search") : qsTr("Search"); onPicked: pane.find(!pane.book.finding) }
        InkwellButton { icon: pane.wide ? "narrow" : "widen"; label: pane.wide ? qsTr("Make it narrow") : qsTr("Make it wide"); onPicked: pane.wideAsked() }
        InkwellButton { icon: "close"; label: qsTr("Close"); onPicked: pane.closeAsked() }
    }

    // ── the line ──
    Item {
        id: line
        anchors { left: parent.left; right: parent.right; top: date.bottom; topMargin: 12 }
        height: 46
        readonly property var parsed: pane.book.finding || field.text.trim() === "" ? null : pane.book.read(field.text)
        LineIcon {
            x: 2; anchors.verticalCenter: parent.verticalCenter
            width: 17; height: 17
            name: pane.book.finding ? "lens" : pane.book.tab === "todo" || (line.parsed && line.parsed.kind === "todo") ? "ring" : "lines"
            color: Theme.textSecondary
        }
        TextInput {
            id: field
            anchors { left: parent.left; leftMargin: 32; right: parent.right; verticalCenter: parent.verticalCenter }
            focus: true
            clip: true
            selectByMouse: true
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            font { family: Theme.font; pixelSize: Math.round(Theme.sizeLg * 1.33); weight: Font.Light }
            cursorDelegate: Rectangle { width: 1.5; color: Theme.signal; visible: field.activeFocus }
            Accessible.role: Accessible.EditableText
            Accessible.name: pane.book.finding ? qsTr("Search your notes") : qsTr("Write something")
            onTextChanged: { pane.book.now = Date.now(); if (pane.book.fault !== "") pane.book.fault = ""; if (pane.book.finding) pane.book.query = text }
            Keys.onPressed: e => {
                const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                if (pane.keyFilter && pane.keyFilter(e)) {}
                else if (enter && pane.book.finding) pane.select(pane.book.near("", 1))
                else if (enter) pane.keep()
                else if (e.key === Qt.Key_Down && pane.scratching) pad.forceActiveFocus()
                else if (e.key === Qt.Key_Down) { const k = pane.book.near("", 1); if (k) pane.select(k) }
                else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier) && text === "" && pane.book.undoStep) pane.book.undo()
                else return
                e.accepted = true
            }
            NotesText { visible: field.text === "" && pane.awayKey === ""; anchors.verticalCenter: parent.verticalCenter; font: field.font; color: Theme.textSecondary; text: pane.book.finding ? qsTr("Search your notes") : qsTr("Write something"); Accessible.ignored: true }
        }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.text; opacity: field.activeFocus ? 0.44 : 0.15 }
    }
    NotesText {
        id: hint
        role: "sub"
        anchors { left: parent.left; leftMargin: 32; right: parent.right; top: line.bottom; topMargin: 4 }
        height: 18
        text: pane.book.fault !== "" ? pane.book.fault : pane.book.finding ? "" : pane.book.hint(field.text)
        color: text.indexOf("[!]") === 0 ? Theme.warning : Theme.textSecondary
    }

    // ── the five words ──
    Row {
        id: tabs
        anchors { top: hint.bottom }
        visible: !pane.book.finding
        height: visible ? 40 : 0
        spacing: 20
        Accessible.role: Accessible.PageTabList
        Repeater {
            model: [["all", qsTr("All")], ["todo", qsTr("To do")], ["vault", qsTr("Vault")], ["days", qsTr("Days")], ["scratch", qsTr("Scratch")]]
            Item {
                id: tab
                required property var modelData
                readonly property bool on: pane.book.tab === tab.modelData[0]
                width: word.implicitWidth; height: 40
                activeFocusOnTab: true
                Accessible.role: Accessible.PageTab
                Accessible.name: word.text
                Accessible.onPressAction: pane.setTab(tab.modelData[0])
                Keys.onSpacePressed: pane.setTab(tab.modelData[0])
                Keys.onReturnPressed: pane.setTab(tab.modelData[0])
                NotesText { id: word; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Math.round(Theme.sizeLg * 1.17); text: tab.modelData[1]; color: tab.on || tab.activeFocus || tabArea.containsMouse ? Theme.text : Theme.textSecondary }
                Rectangle { visible: tab.on || tab.activeFocus; y: 31; width: parent.width; height: 1.5; color: Theme.signal; opacity: tab.on ? 1 : 0.5 }
                MouseArea { id: tabArea; anchors.fill: parent; anchors.leftMargin: -8; anchors.rightMargin: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pane.setTab(tab.modelData[0]) }
            }
        }
    }
    NotesDays {
        id: week
        anchors { left: parent.left; right: parent.right; top: tabs.bottom }
        visible: pane.book.tab === "days" && !pane.book.finding
        height: visible ? 64 : 0
        book: pane.book
        onPicked: d => { pane.book.day = d; pane.changed() }
    }

    // ── the rows, or the scratch page ──
    Item {
        id: rolls
        anchors { left: parent.left; right: parent.right; top: week.bottom; topMargin: 4; bottom: foot.top }
        ListView {
            id: list
            anchors.fill: parent
            visible: !pane.scratching
            clip: true
            topMargin: 10; bottomMargin: 32
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 0
            activeFocusOnTab: false
            keyNavigationEnabled: false
            model: ScriptModel { values: pane.book.keys }
            delegate: NotesRow {
                width: ListView.view.width
                book: pane.book
                current: list.activeFocus && pane.cur === modelData
                chosen: pane.wide && pane.openId === modelData
                away: pane.awayKey === modelData
                onTicked: pane.tick(modelData)
                onDropped: pane.drop(modelData)
                onOpened: pane.openAsked(modelData)
            }
            displaced: Transition { NumberAnimation { property: "y"; duration: Theme.animMs(240); easing.type: Easing.OutCubic } }
            Keys.onPressed: e => {
                const k = pane.cur, row = pane.book.byKey[k]
                if (e.key === Qt.Key_Down) { const d = pane.book.near(k, 1); if (d) pane.select(d) }
                else if (e.key === Qt.Key_Up) pane.select(pane.book.near(k, -1))
                else if (!row) return
                else if (row.place) { if (e.key === Qt.Key_Delete && row.own) pane.dropPlace(row.place); else if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space, Qt.Key_Right, Qt.Key_Left].indexOf(e.key) >= 0) pane.book.openPlace(row.place); else return }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (row.open) pane.openAsked(k) }
                else if (e.key === Qt.Key_Space) { if (row.n.kind === "todo") pane.tick(k) }
                else if (e.key === Qt.Key_Delete) pane.drop(k)
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Left) pane.book.menuKey = e.key === Qt.Key_Right ? k : ""
                else if (e.text.length === 1 && e.text.charCodeAt(0) > 32 && e.text.charCodeAt(0) !== 127 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) { field.forceActiveFocus(); field.insert(field.cursorPosition, e.text) }
                else return
                e.accepted = true
            }
        }
        NotesText {
            visible: !pane.scratching && pane.book.rows.length === 0
            x: 32; y: 20
            width: parent.width - x
            wrapMode: Text.Wrap
            color: Theme.textSecondary
            text: pane.book.finding ? (pane.book.query.trim() === "" ? "" : qsTr("Nothing found")) : pane.book.tab === "days" ? qsTr("Nothing on this day") : qsTr("Nothing here yet")
        }
        NotesPad {
            id: pad
            anchors.fill: parent
            visible: pane.scratching
            keyFilter: pane.keyFilter
            hint: qsTr("Anything at all. It is always here.")
            name: qsTr("Scratch")
            source: NotesService.padText
            onEdited: NotesService.setPad(pad.text)
            onLeftTop: field.forceActiveFocus()
        }
        Rectangle { width: parent.width; height: 12; gradient: Gradient { GradientStop { position: 0; color: pane.ink } GradientStop { position: 1; color: Qt.rgba(pane.ink.r, pane.ink.g, pane.ink.b, 0) } } }
        Rectangle { width: parent.width; height: 28; anchors.bottom: parent.bottom; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(pane.ink.r, pane.ink.g, pane.ink.b, 0) } GradientStop { position: 1; color: pane.ink } } }
    }

    // ── the way back ──
    Item {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 28
        NotesText {
            id: say
            role: "sub"
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width - 70)
            text: pane.book.trouble !== "" && pane.book.fault === "" ? pane.book.trouble : pane.book.undoStep ? pane.book.undoStep.say : ""
            color: text.indexOf("[!]") === 0 ? Theme.warning : Theme.textSecondary
        }
        NotesText {
            id: undoWord
            visible: pane.book.undoStep !== null
            role: "sub"
            anchors { left: say.right; leftMargin: say.text === "" ? 0 : 12; verticalCenter: parent.verticalCenter }
            color: Theme.text
            font.underline: true
            text: qsTr("Undo")
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: text
            Accessible.onPressAction: pane.book.undo()
            Keys.onSpacePressed: { pane.book.undo(); field.forceActiveFocus() }
            Keys.onReturnPressed: { pane.book.undo(); field.forceActiveFocus() }
            Rectangle { visible: parent.activeFocus; anchors.fill: parent; anchors.margins: -3; color: "transparent"; border.width: 1; border.color: Theme.signal; radius: Theme.corner(3) }
            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: pane.book.undo() }
        }
    }
}
