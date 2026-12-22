pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N
import "../../services/notes/NotesRepeat.js" as R

// NotesEditor — the stage's editor pane (it takes NotesList's place while a note is open): a title line over a wrapped,
// scrolling body. Autosaves 600 ms after typing stops (NotesService.update(id, { text, body })) and flushes on close,
// when the stage hides and on destruction. An empty title saves the body's first line as the title; title and body
// both empty is never written over the item (the old text stays). A save the store refuses keeps the editor open: Esc
// shows the "[!]", Esc again discards; a hide or destruction parks the text in Ui.noteEditorDraft for the next open.
FocusScope {
    id: root
    property string itemId: ""
    property var keyFilter: null              // (KeyEvent) -> bool: the stage's Ctrl+Tab, checked first
    property string fault: ""                 // "[!] …": the store refused the last save (the fields keep the text)
    property bool empty: false                // title and body both empty: nothing is written (the item keeps its text)
    property bool discardArmed: false         // Esc pressed on a refused save: Esc again discards the edit
    property string _editing: ""              // the id whose text the fields hold (saves go there, not to itemId)
    property bool _dirty: false
    property bool _loading: false
    readonly property var item: NotesService.items.find(n => n.id === root._editing) ?? null
    signal closeRequested(string message)     // message: what the stage's status line should say ("" = nothing)

    function focusBody() { body.forceActiveFocus(); body.cursorPosition = body.length }

    // -> "ok" (written, unchanged or the item is gone) | "empty" (nothing to keep) | "refused" (the store said no)
    function _write() {
        saveTimer.stop()
        if (!_dirty || _editing === "") return "ok"
        const old = NotesService.items.find(n => n.id === _editing)
        if (!old) { _dirty = false; return "ok" }
        const p = N.editorPatch(title.text, body.text)
        empty = !p
        if (!p) return "empty"
        if ((p.text !== old.text || p.body !== old.body) && !NotesService.update(_editing, p)) {
            fault = "[!] " + (NotesService.saveError || qsTr("NOT SAVED"))
            return "refused"
        }
        _dirty = false
        fault = ""
        discardArmed = false
        _clearDraft()
        return "ok"
    }
    function flush() { return _write() === "ok" }
    // the stage hides or the editor goes: a refused save is parked in Ui.noteEditorDraft (the next open restores it)
    function park() { if (_write() === "refused") Ui.parkEditorDraft(_editing, title.text, body.text) }
    function _clearDraft() { Ui.clearEditorDraft(_editing) }
    // -> true when the editor closed. A refused save stays open; with allowDiscard (Esc) a second press discards it
    function leave(allowDiscard) {
        const state = _write()
        const act = N.leaveAction(state, allowDiscard, discardArmed)
        if (act === "stay") { if (allowDiscard) discardArmed = true; return false }
        if (act === "discard") { _dirty = false; _clearDraft() }
        closeRequested(state === "empty" ? "[!] " + qsTr("EMPTY · OLD TEXT KEPT") : act === "discard" ? qsTr("EDIT DISCARDED") : "")
        return true
    }
    function restoreDraft(d) { title.text = d.title; body.text = d.body }   // after itemId = d.id loaded: dirty, autosave retries
    function load() {
        const n = NotesService.items.find(x => x.id === itemId)
        const parked = n && Ui.noteEditorDrafts ? Ui.noteEditorDrafts[n.id] : null
        _loading = true
        _editing = n ? n.id : ""
        title.text = parked ? parked.title : (n ? n.text : "")
        body.text = parked ? parked.body : (n ? n.body : "")
        _loading = false
        _dirty = Boolean(parked)
        fault = ""
        empty = false
        discardArmed = false
        flick.contentY = 0
    }
    function edited() {
        if (_loading) return
        _dirty = true
        fault = ""
        discardArmed = false
        saveTimer.restart()
    }

    onItemIdChanged: { park(); load() }
    Component.onCompleted: load()
    Component.onDestruction: park()
    onItemChanged: if (_editing !== "" && !item) closeRequested("")   // removed elsewhere

    Timer { id: saveTimer; interval: 600; onTriggered: root.flush() }   // a typing pause, not motion: no animMs

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Note editor")

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {   // what is open, and whether it is saved
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: 10
            LauncherLabel { text: root.item ? (root.item.kind === "note" ? "¶ " + qsTr("NOTE") : root.item.kind === "todo" ? "[ ] " + qsTr("TO-DO") : "· " + qsTr("SCRATCH")) : ""; color: Theme.text; font.pixelSize: Theme.sizeRead; font.weight: Font.DemiBold }
            LauncherLabel { visible: !!root.item && root.item.day !== ""; text: root.item && root.item.day ? N.dayLabel(root.item.day) + (root.item.repeat ? " · " + R.repeatLabel(root.item.repeat) : "") : ""; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            Item { Layout.fillWidth: true }
            LauncherLabel {
                text: root.fault !== "" ? root.fault : root.empty ? qsTr("EMPTY · NOT SAVED") : root._dirty ? qsTr("EDITING") : qsTr("SAVED")
                color: root.fault !== "" ? Theme.warning : Theme.textSecondary
                font.pixelSize: Theme.sizeRead
            }
        }

        Rectangle {   // the title well
            Layout.fillWidth: true; Layout.preferredHeight: 40; radius: Theme.corner(8)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.46)
            border.width: 1; border.color: title.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
            Rectangle { x: 0; y: 7; width: 2; height: parent.height - 14; radius: 1; color: title.activeFocus ? Theme.signal : Theme.prismPrimary; opacity: title.activeFocus ? 1 : 0.45 }
            TextInput {
                id: title
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                selectedTextColor: Theme.text
                clip: true
                selectByMouse: true
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl; weight: Font.DemiBold }
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Note title")
                onTextChanged: root.edited()
                Keys.onPressed: e => {
                    if (root.keyFilter && root.keyFilter(e)) return
                    const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                    if (e.key === Qt.Key_Escape) root.leave(true)
                    else if ((enter || e.key === Qt.Key_Down || e.key === Qt.Key_Tab) && !(e.modifiers & Qt.ControlModifier)) root.focusBody()
                    else return
                    e.accepted = true
                }
                Text { visible: title.text.length === 0; text: qsTr("Title (empty = the first line)"); color: Theme.textSecondary; font: title.font }
            }
        }

        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: Theme.corner(8)
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.46)
            border.width: 1; border.color: body.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
            Rectangle { x: 0; y: 8; width: 2; height: parent.height - 16; radius: 1; color: body.activeFocus ? Theme.signal : Theme.prismPrimary; opacity: body.activeFocus ? 1 : 0.45 }

            Flickable {
                id: flick
                anchors { fill: parent; margins: 10 }
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, body.contentHeight + 8)
                boundsBehavior: Flickable.StopAtBounds
                function follow(r) {   // keep the caret in view
                    if (r.y < contentY) contentY = r.y
                    else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height
                }

                TextEdit {
                    id: body
                    width: flick.width
                    height: Math.max(flick.height, contentHeight + 8)
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    color: Theme.text
                    selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                    selectedTextColor: Theme.text
                    selectByMouse: true
                    font { family: Theme.font; pixelSize: Theme.sizeMd }
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Note body")
                    onTextChanged: root.edited()
                    onCursorRectangleChanged: flick.follow(cursorRectangle)
                    Keys.onPressed: e => {
                        if (root.keyFilter && root.keyFilter(e)) return
                        if (e.key === Qt.Key_Escape) root.leave(true)
                        else if (e.key === Qt.Key_Backtab) title.forceActiveFocus()
                        else return
                        e.accepted = true
                    }
                    Text { visible: body.text.length === 0; text: qsTr("Write…"); color: Theme.textSecondary; font: body.font }
                }
            }
        }
    }
}
