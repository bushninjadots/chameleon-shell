pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// NotesSide — the Notes Side's content (inside NotesSideFrame's panel): the scratchpad on top (one plain-text area,
// NotesService.padText: saved ~600 ms after typing, on close and on teardown), a hairline, then TO-DO: an "add a to-do"
// field (Enter adds; "@fri 14:30" dates it; a refusal shows its [!] line and keeps the text) over SideTodoList.
// The scratch has focus from creation, before the panel has unfolded, so keys typed while it opens land there.
// Keys: Tab / Shift+Tab switch scratch ↔ field; Down in the field enters the list; Esc closes (dismissRequested);
// Ctrl+E opens the full notes view. Nothing typed is lost: the pad is flushed and the field parked in
// Ui.noteSideTodoDraft when it closes or goes, and restored on the next open.
// Ink (the frame's SideInk, motion only — the text is always the real TextEdit / Text): a key in the scratch sheds ≤ 6
// grains off the caret; an added to-do flies from the field to its row as a cloud of its glyphs (SideTodoList.arrive).
FocusScope {
    id: side
    property bool open: true
    property string today: TimeService.dayKey(new Date())   // the frame's todayKey (refreshed at midnight)
    property alias scratch: scratch
    property alias field: field
    property alias list: todoList
    property alias padWarning: padWarn
    property string message: ""               // the last refusal from NotesService.capture
    property string typed: ""                 // field.text, kept on the root: children may be gone at destruction
    property SideInk ink: null                // the frame's ink layer (SideInk): caret shed, add-flight, tick burst; null = none
    property bool _sync: false                // the scratch's text set from the pad, not typed: no shed
    readonly property var parsed: N.parseCapture(field.text, "todo", Date.now())
    readonly property string status: message !== "" ? message
        : NotesService.saveError !== "" ? "[!] " + NotesService.saveError   // notes.json faults: a tick or Delete refused, writes failing
        : field.text.trim() === "" ? ""
        : parsed.hint.indexOf("[!]") === 0 || parsed.day !== "" ? parsed.hint : ""
    signal dismissRequested()

    function focusScratch() { scratch.forceActiveFocus() }
    function focusField() { field.forceActiveFocus() }
    function park() { NotesService.flushPad(); Ui.noteSideTodoDraft = typed }
    function restore() {
        if (Ui.noteSideTodoDraft !== "" && field.text === "") { field.text = Ui.noteSideTodoDraft; field.cursorPosition = field.length }
        Ui.noteSideTodoDraft = ""
        _sync = true
        if (scratch.text !== NotesService.padText) scratch.text = NotesService.padText
        _sync = false
        scratch.cursorPosition = scratch.length   // carry on where the pad ends
        focusScratch()
    }
    function submit() {
        if (field.text.trim() === "") return
        // the cloud starts on the glyphs as typed and shown (the raw text, "@fri 14:30" too; a long line scrolled left)
        const raw = field.text, x0 = field.positionToRectangle(0).x, o = ink ? field.mapToItem(ink, x0, 0) : null
        const from = o ? { x: o.x, y: o.y, w: field.contentWidth, h: field.height } : null
        const r = NotesService.capture(field.text, "todo")
        if (!r.ok) { message = r.message; return }   // keep the text: fix it or retry
        field.selectAll(); field.remove(0, field.length)
        if (from && r.id) todoList.arrive(r.id, from, field.font, raw)   // the typed line flies to its row as ink
    }
    // a few grains off the caret, where the scratch's text just changed (≤ 6 a key; gone within ~0.5 s)
    function shed() {
        if (!ink || !scratch.activeFocus) return
        const r = scratch.cursorRectangle, p = scratch.mapToItem(ink, r.x, r.y)
        ink.caret(p.x, p.y, r.height)
    }
    function expand() { park(); Ui.notesOpen = true }
    // Esc and Ctrl+E from anywhere in the panel -> true when handled
    function sideKey(e) {
        if (e.key === Qt.Key_Escape) { park(); dismissRequested() }
        else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_E) expand()
        else return false
        return true
    }
    onOpenChanged: if (open) restore(); else park()
    Component.onCompleted: restore()
    Component.onDestruction: { NotesService.flushPad(); if (typed !== "") Ui.noteSideTodoDraft = typed }
    Keys.onPressed: e => { if (side.sideKey(e)) e.accepted = true }
    Connections {   // the pad changed on disk (another shell) while shown: take it
        target: NotesService
        function onPadTextChanged() {
            if (scratch.text === NotesService.padText) return
            const c = scratch.cursorPosition
            side._sync = true
            scratch.text = NotesService.padText
            side._sync = false
            scratch.cursorPosition = Math.min(c, scratch.length)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        LauncherLabel {   // the pad cannot be saved: say so, in plain words
            id: padWarn
            visible: NotesService.padError !== ""
            Layout.fillWidth: true
            text: "[!] " + NotesService.padError
            color: Theme.warning
            font.pixelSize: Theme.sizeMd
            wrapMode: Text.WordWrap
        }

        Rectangle {   // the scratchpad
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(side.height * 0.45)
            color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 1)
            border.width: 1
            border.color: scratch.activeFocus ? Theme.signal : Theme.hairline
            radius: 4

            Flickable {
                id: flick
                anchors { fill: parent; margins: 10 }
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, scratch.contentHeight)
                boundsBehavior: Flickable.StopAtBounds
                function follow(r) {   // keep the caret in view
                    if (r.y < contentY) contentY = r.y
                    else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height
                }
                TextEdit {
                    id: scratch
                    width: flick.width
                    height: Math.max(flick.height, contentHeight)
                    focus: true
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    color: Theme.text
                    selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                    selectedTextColor: Theme.text
                    selectByMouse: true
                    font { family: Theme.font; pixelSize: Theme.sizeLg }
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Scratchpad")
                    onTextChanged: { NotesService.setPad(scratch.text); if (scratch.activeFocus && !side._sync) Qt.callLater(side.shed) }
                    onCursorRectangleChanged: flick.follow(cursorRectangle)
                    Keys.onPressed: e => {
                        if (side.sideKey(e)) e.accepted = true
                        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { side.focusField(); e.accepted = true }
                    }
                    Text {
                        visible: scratch.text.length === 0
                        text: qsTr("Scratch — always here")
                        color: Theme.textSecondary
                        font: scratch.font
                        Accessible.ignored: true
                    }
                }
            }
            MouseArea {   // a click in the empty part of the pad puts the caret at the end
                anchors.fill: parent
                z: -1
                onClicked: { side.focusScratch(); scratch.cursorPosition = scratch.length }
            }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline; Accessible.ignored: true }

        LauncherLabel {
            text: NotesService.openTodos > 0 ? qsTr("TO-DO · %1").arg(NotesService.openTodos) : qsTr("TO-DO")
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeSm
            Accessible.role: Accessible.Heading
        }

        Rectangle {   // the add-a-to-do field
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 1)
            border.width: 1
            border.color: field.activeFocus ? Theme.signal : Theme.hairline
            radius: 4

            LauncherLabel {
                id: plus
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                text: "+"
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeLg
                Accessible.ignored: true
            }
            TextInput {
                id: field
                anchors { left: plus.right; right: parent.right; leftMargin: 10; rightMargin: 12; verticalCenter: parent.verticalCenter }
                color: Theme.text
                selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                selectedTextColor: Theme.text
                selectByMouse: true
                clip: true
                activeFocusOnTab: false
                font { family: Theme.font; pixelSize: Theme.sizeLg }
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Add a to-do")
                Accessible.description: side.status
                onTextChanged: { side.typed = text; side.message = "" }
                Keys.onPressed: e => {
                    const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                    if (side.sideKey(e)) {}
                    else if (enter) side.submit()
                    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) side.focusScratch()
                    else if (e.key === Qt.Key_Down) todoList.enter()
                    else return
                    e.accepted = true
                }
                Text {
                    visible: field.text.length === 0
                    text: qsTr("Add a to-do · @fri 14:30 dates it")
                    color: Theme.textSecondary
                    font: field.font
                    elide: Text.ElideRight
                    width: field.width
                    Accessible.ignored: true
                }
            }
        }

        LauncherLabel {   // what Enter will store, or why it can't
            visible: side.status !== ""
            Layout.fillWidth: true
            text: side.status
            color: side.status.indexOf("[!]") === 0 ? Theme.warning : Theme.textSecondary
            font.pixelSize: Theme.sizeSm
            wrapMode: Text.WordWrap
        }

        SideTodoList {
            id: todoList
            today: side.today
            ink: side.ink
            Layout.fillWidth: true
            Layout.fillHeight: true
            onBackToField: side.focusField()
            onToScratch: side.focusScratch()
            onTypeToField: text => field.insert(field.cursorPosition, text)
        }
    }
}
