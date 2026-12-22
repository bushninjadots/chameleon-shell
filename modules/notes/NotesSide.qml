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
// Ctrl+E opens the full notes view. Ctrl+Tab (or a click on the labels) switches the lower area between TO-DO and NOTES
// (SideNoteList: "+ New note", the notes; a click or Enter opens one in SideNoteEditor, inside the panel; Esc or
// "‹ back" returns). A note or to-do made here carries the tag of the window the panel sits beside (targetWin, the
// frame's), and that window's items come first. Deleting a note (Delete, or "delete" in its editor) keeps an undo
// ~5 s (Ctrl+Z or a click on the line restores it whole). Nothing typed is lost: the pad is flushed and the field parked in
// Ui.noteSideTodoDraft when it closes or goes, and restored on the next open.
// Ink (the frame's SideInk, motion only — the text is always the real TextEdit / Text): a key in the scratch sheds ≤ 12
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
    property var targetWin: null              // the window the panel sits beside (the frame's targetWin): {address, class, title} or null
    readonly property var winTag: N.cleanSrc(targetWin)   // its tag for new items, and what puts its items first
    property string mode: "todo"              // the lower area: "todo" | "notes"
    property string editingId: ""             // the note open in the editor ("" = the list)
    property string noteTyped: ""             // the new-note field's text, kept on the root: children may be gone at destruction
    property var undoItem: null               // the note just deleted, whole, for ~undoMs
    property int undoMs: 5000
    readonly property int noteCount: N.ofKind(NotesService.items, "note").length
    readonly property bool todoShown: mode === "todo" && editingId === ""
    readonly property bool notesShown: mode === "notes" && editingId === ""
    property alias noteList: noteList
    property alias editor: editor
    property alias todoTab: todoBtn.lbl
    property alias notesTab: notesBtn.lbl
    property SideInk ink: null                // the frame's ink layer (SideInk): caret shed, add-flight, tick burst; null = none

    component LensTab: Rectangle {
        id: lt
        required property string modeKey
        required property string title
        property alias lbl: lbl
        readonly property bool on: side.mode === modeKey
        Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.corner(5)
        color: on ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.88) : "transparent"
        LauncherLabel {
            id: lbl; anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: lt.title; color: lt.on ? Theme.text : Theme.textSecondary; font.pixelSize: Theme.sizeSm
            Accessible.role: Accessible.Button
        }
        Rectangle { visible: lt.on; anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12 } height: 2; radius: 1; color: Theme.prismPrimary }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: side.setMode(lt.modeKey) }
    }
    property bool _rescued: false             // a vanished note's draft went to the new-note field this time open: show NOTES
    property bool _sync: false                // the scratch's text set from the pad, not typed: no shed
    property int _fieldLen: 0
    property double parseNow: Date.now()
    readonly property var parsed: N.parseCapture(field.text, "todo", parseNow)
    readonly property string status: message !== "" ? message
        : NotesService.saveError !== "" ? "[!] " + NotesService.saveError   // notes.json faults: a tick or Delete refused, writes failing
        : field.text.trim() === "" ? ""
        : parsed.hint.indexOf("[!]") === 0 || parsed.day !== "" ? parsed.hint : ""
    signal dismissRequested()

    function focusScratch() { scratch.forceActiveFocus() }
    function focusField() { if (mode === "notes") noteList.focusField(); else field.forceActiveFocus() }
    function setMode(m) {
        if (editingId !== "") closeEditor()
        if (mode !== m && ink && ink.live) {
            const tab = m === "todo" ? todoTab : notesTab, p = tab.mapToItem(ink, 0, 0)
            ink.burst({ x: p.x, y: p.y, w: tab.width, h: tab.height }, 26)
        }
        mode = m
        focusField()
    }
    function openNote(id) {
        if (!editor.open(id)) { if (editor.dirty) editingId = editor.itemId; return }   // unsaved text stays in view
        editingId = id
    }
    function closeEditor() {
        const id = editingId
        editor.flush()
        editingId = ""
        noteList.selectedId = id
        if (!noteList.enter()) noteList.focusField()
    }
    // delete a note (from the list or its editor): gone at once, kept whole for the undo
    function deleteNote(id) {
        if (editingId === id) editor.flush()
        const n = NotesService.items.find(x => x.id === id)
        if (!n) return
        const copy = ShellState.clone(n)
        if (!NotesService.remove(id)) return
        undoItem = copy
        undoTimer.interval = undoMs
        undoTimer.restart()
        if (editingId === id) { editor.dirty = false; editingId = ""; if (!noteList.enter()) noteList.focusField() }
    }
    function undoDelete() {
        const n = undoItem
        if (!n) return
        if (!NotesService.restore(n)) { noteList.message = "[!] " + (NotesService.saveError || qsTr("NOT RESTORED")); return }   // the offer stays
        undoTimer.stop()
        undoItem = null
        noteList.selectedId = n.id
    }
    function park() { _rescued = false; NotesService.flushPad(); editor.park(); Ui.noteSideTodoDraft = typed; Ui.noteSideNoteDraft = noteTyped }
    function restore() {
        if (Ui.noteSideTodoDraft !== "" && field.text === "") { field.text = Ui.noteSideTodoDraft; field.cursorPosition = field.length }
        Ui.noteSideTodoDraft = ""
        if (Ui.noteSideNoteDraft !== "" && noteList.field.text === "") { noteList.field.text = Ui.noteSideNoteDraft; noteList.field.cursorPosition = noteList.field.length }
        Ui.noteSideNoteDraft = ""
        const d = Ui.noteSideEditorDraft   // a save the store refused at the last close
        if (d && !editor.dirty) {
            const back = editor.restoreDraft(d)
            const moved = !back && noteList.adopt(N.draftText(d))   // its note is gone: the text moves to the new-note field
            if (moved) _rescued = true
            if (back || moved || N.draftText(d) === "") Ui.noteSideEditorDraft = null   // an empty draft has nothing to keep
        }
        editingId = editor.dirty && editor.itemId !== "" ? editor.itemId : ""   // a refused save is not dropped on reopen
        mode = editingId !== "" || _rescued ? "notes" : "todo"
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
        const r = NotesService.capture(field.text, "todo", winTag)
        if (!r.ok) { message = r.message; return }   // keep the text: fix it or retry
        field.selectAll(); field.remove(0, field.length)
        if (from && r.id) todoList.arrive(r.id, from, field.font, raw)   // the typed line flies to its row as ink
    }
    // a few grains off the caret, where the scratch's text just changed (≤ 12 a key; gone within ~0.5 s)
    function shed() {
        if (!ink || !scratch.activeFocus) return
        const r = scratch.cursorRectangle, p = scratch.mapToItem(ink, r.x, r.y)
        ink.caret(p.x, p.y, r.height)
    }
    function expand() { park(); Ui.notesOpen = true }
    // Esc and Ctrl+E from anywhere in the panel -> true when handled
    function sideKey(e) {
        if (e.key === Qt.Key_Escape) { if (editingId !== "") editor.leave(); else { park(); dismissRequested() } }
        else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_E) expand()
        else if ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Tab) setMode(mode === "todo" ? "notes" : "todo")
        else return false
        return true
    }
    onOpenChanged: { if (open) { parseNow = Date.now(); restore() } else park() }
    Component.onCompleted: { parseNow = Date.now(); restore() }
    Timer { interval: 60000; repeat: true; running: side.open; onTriggered: side.parseNow = Date.now() }
    Component.onDestruction: { NotesService.flushPad(); if (typed !== "") Ui.noteSideTodoDraft = typed; if (noteTyped !== "") Ui.noteSideNoteDraft = noteTyped }
    Timer { id: undoTimer; onTriggered: { if (noteList.message.indexOf("[!]") === 0 && side.undoItem) restart(); else side.undoItem = null } }   // a refused restore's [!] keeps the offer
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
            id: padWarn; visible: NotesService.padError !== ""; Layout.fillWidth: true
            text: "[!] " + NotesService.padError; color: Theme.warning; font.pixelSize: Theme.sizeMd; wrapMode: Text.WordWrap
        }

        Rectangle {   // the scratchpad: Monolith smoked editorial surface + left ink rail
            Layout.fillWidth: true; Layout.preferredHeight: Math.round(side.height * 0.45); radius: Theme.corner(8)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.46); border.width: 1
            border.color: scratch.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
            Rectangle { x: 0; y: 8; width: 2; height: parent.height - 16; radius: 1; color: Theme.prismPrimary; opacity: 0.45; visible: !scratch.activeFocus }
            Rectangle { x: 0; y: 8; width: 2; height: parent.height - 16; radius: 1; color: Theme.signal; visible: scratch.activeFocus }

            Flickable {
                id: flick; anchors { fill: parent; margins: 10 }
                clip: true
                contentWidth: width; contentHeight: Math.max(height, scratch.contentHeight); boundsBehavior: Flickable.StopAtBounds
                function follow(r) { if (r.y < contentY) contentY = r.y; else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height }
                TextEdit {
                    id: scratch; width: flick.width; height: Math.max(flick.height, contentHeight); focus: true
                    wrapMode: TextEdit.Wrap; textFormat: TextEdit.PlainText; color: Theme.text; selectByMouse: true
                    selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30); selectedTextColor: Theme.text
                    font { family: Theme.font; pixelSize: Theme.sizeLg }
                    Accessible.role: Accessible.EditableText; Accessible.name: qsTr("Scratchpad")
                    onTextChanged: { NotesService.setPad(scratch.text); if (scratch.activeFocus && !side._sync) Qt.callLater(side.shed) }
                    onCursorRectangleChanged: flick.follow(cursorRectangle)
                    Keys.onPressed: e => {
                        if (side.sideKey(e)) e.accepted = true
                        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { side.focusField(); e.accepted = true }
                    }
                    Text { visible: scratch.text.trim().length === 0; text: qsTr("Scratch — always here"); color: Theme.textSecondary; font: scratch.font; Accessible.ignored: true }
                }
            }
            MouseArea { anchors.fill: parent; z: -1; onClicked: { side.focusScratch(); scratch.cursorPosition = scratch.length } }
        }

        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 1; opacity: 0.55; Accessible.ignored: true
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.2; color: Theme.hairline } GradientStop { position: 0.8; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } }
        }

        Rectangle {   // segmented lens switch: TO-DO · n  |  NOTES · n (Ctrl+Tab)
            visible: side.editingId === ""; Layout.fillWidth: true; Layout.preferredHeight: 28; radius: Theme.corner(7)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.50); border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
            RowLayout {
                anchors { fill: parent; margins: 2 }
                spacing: 4
                LensTab { id: todoBtn; modeKey: "todo"; title: NotesService.openTodos > 0 ? qsTr("TO-DO · %1").arg(NotesService.openTodos) : qsTr("TO-DO") }
                LensTab { id: notesBtn; modeKey: "notes"; title: side.noteCount > 0 ? qsTr("NOTES · %1").arg(side.noteCount) : qsTr("NOTES") }
            }
        }

        Rectangle {   // the add-a-to-do capsule
            visible: side.todoShown; Layout.fillWidth: true; Layout.preferredHeight: 38; radius: Theme.corner(8)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.50); border.width: 1
            border.color: field.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)

            LauncherLabel { id: plus; anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter } text: "+"; color: Theme.textSecondary; font.pixelSize: Theme.sizeLg; Accessible.ignored: true }
            TextInput {
                id: field; anchors { left: plus.right; right: parent.right; leftMargin: 10; rightMargin: 12; verticalCenter: parent.verticalCenter }
                color: Theme.text; selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30); selectedTextColor: Theme.text
                selectByMouse: true; clip: true; activeFocusOnTab: false; font { family: Theme.font; pixelSize: Theme.sizeLg }
                Accessible.role: Accessible.EditableText; Accessible.name: qsTr("Add a to-do"); Accessible.description: side.status
                onTextChanged: {
                    side.typed = text; side.message = ""
                    if (text.length > side._fieldLen && activeFocus && side.ink && side.ink.live) {
                        const r = cursorRectangle, p = mapToItem(side.ink, r.x, r.y)
                        side.ink.caret(p.x, p.y, r.height)
                    }
                    side._fieldLen = text.length
                }
                Keys.onPressed: e => {
                    const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                    if (side.sideKey(e)) {} else if (enter) side.submit()
                    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) side.focusScratch()
                    else if (e.key === Qt.Key_Down) todoList.enter(); else return; e.accepted = true
                }
                Text { visible: field.text.length === 0; text: qsTr("Add a to-do · @fri 14:30 dates it"); color: Theme.textSecondary; font: field.font; elide: Text.ElideRight; width: field.width; Accessible.ignored: true }
            }
        }

        LauncherLabel {   // what Enter will store, or why it can't
            visible: side.todoShown && side.status !== ""; Layout.fillWidth: true; text: side.status
            color: side.status.indexOf("[!]") === 0 ? Theme.warning : Theme.textSecondary; font.pixelSize: Theme.sizeSm; wrapMode: Text.WordWrap
        }

        SideTodoList {
            id: todoList
            visible: side.todoShown
            today: side.today
            ink: side.ink
            winTag: side.winTag
            Layout.fillWidth: true
            Layout.fillHeight: true
            onBackToField: side.focusField()
            onToScratch: side.focusScratch()
            onTypeToField: text => field.insert(field.cursorPosition, text)
        }

        SideNoteList {
            id: noteList
            visible: side.notesShown
            winTag: side.winTag
            keyFilter: e => side.sideKey(e)
            undoOffer: side.undoItem !== null
            Layout.fillWidth: true
            Layout.fillHeight: true
            onTypedChanged: side.noteTyped = typed
            onToScratch: side.focusScratch()
            onOpenRequested: id => side.openNote(id)
            onRemoveRequested: id => side.deleteNote(id)
            onUndoRequested: side.undoDelete()
        }

        SideNoteEditor {
            id: editor
            visible: side.editingId !== ""
            ink: side.ink
            keyFilter: e => side.sideKey(e)
            Layout.fillWidth: true
            Layout.fillHeight: true
            onBackRequested: side.closeEditor()
            onDeleteRequested: side.deleteNote(editor.itemId)
        }
    }
}
