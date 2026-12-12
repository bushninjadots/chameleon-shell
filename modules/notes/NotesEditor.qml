pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// NotesEditor — the stage's editor pane (it takes NotesList's place while a note is open): a title line over a wrapped,
// scrolling body. Autosaves 600 ms after typing stops (NotesService.update(id, { text, body })) and flushes on close,
// when the stage hides and on destruction. An empty title saves the body's first line as the title; title and body
// both empty is never written over the item (the old text stays, "[!]" says so). Esc closes (closeRequested).
FocusScope {
    id: root
    property string itemId: ""
    property var keyFilter: null              // (KeyEvent) -> bool: the stage's Ctrl+Tab, checked first
    property string fault: ""                 // "[!] …": the last flush was refused (the old text is kept)
    property string _editing: ""              // the id whose text the fields hold (flush writes there, not to itemId)
    property bool _dirty: false
    property bool _loading: false
    readonly property var item: NotesService.items.find(n => n.id === root._editing) ?? null
    signal closeRequested()

    function focusBody() { body.forceActiveFocus(); body.cursorPosition = body.length }

    // -> true when nothing is pending (written, unchanged or the item is gone); false = refused, fault says why
    function flush() {
        saveTimer.stop()
        if (!_dirty || _editing === "") return true
        const old = NotesService.items.find(n => n.id === _editing)
        if (!old) { _dirty = false; return true }
        const p = N.editorPatch(title.text, body.text)
        if (!p) { fault = "[!] " + qsTr("EMPTY · OLD TEXT KEPT"); return false }
        if (p.text !== old.text || p.body !== old.body) {
            if (!NotesService.update(_editing, p)) { fault = "[!] " + (NotesService.saveError || qsTr("NOT SAVED")); return false }
        }
        _dirty = false
        fault = ""
        return true
    }
    function load() {
        const n = NotesService.items.find(x => x.id === itemId)
        _loading = true
        _editing = n ? n.id : ""
        title.text = n ? n.text : ""
        body.text = n ? n.body : ""
        _loading = false
        _dirty = false
        fault = ""
        flick.contentY = 0
    }
    function edited() {
        if (_loading) return
        _dirty = true
        if (fault !== "") fault = ""
        saveTimer.restart()
    }
    function close() { flush(); closeRequested() }

    onItemIdChanged: { flush(); load() }
    Component.onCompleted: load()
    Component.onDestruction: flush()
    onItemChanged: if (_editing !== "" && !item) closeRequested()   // removed elsewhere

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
            LauncherLabel { visible: !!root.item && root.item.day !== ""; text: root.item && root.item.day ? N.dayLabel(root.item.day) : ""; color: Theme.hudMuted; font.pixelSize: Theme.sizeRead }
            Item { Layout.fillWidth: true }
            LauncherLabel {
                text: root.fault !== "" ? root.fault : root._dirty ? qsTr("EDITING") : qsTr("SAVED")
                color: root.fault !== "" ? Theme.warning : Theme.hudMuted
                font.pixelSize: Theme.sizeRead
            }
        }

        TextInput {   // the title (the item's text)
            id: title
            Layout.fillWidth: true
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
                if (e.key === Qt.Key_Escape) root.close()
                else if ((enter || e.key === Qt.Key_Down || e.key === Qt.Key_Tab) && !(e.modifiers & Qt.ControlModifier)) root.focusBody()
                else return
                e.accepted = true
            }
            Text { visible: title.text.length === 0; text: qsTr("Title (empty = the first line)"); color: Theme.hudMuted; font: title.font }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: title.activeFocus ? Theme.signal : Theme.hairline; opacity: title.activeFocus ? 1 : 0.55 }

        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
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
                    if (e.key === Qt.Key_Escape) root.close()
                    else if (e.key === Qt.Key_Backtab) title.forceActiveFocus()
                    else return
                    e.accepted = true
                }
                Text { visible: body.text.length === 0; text: qsTr("Write…"); color: Theme.hudMuted; font: body.font }
            }
        }
    }
}
