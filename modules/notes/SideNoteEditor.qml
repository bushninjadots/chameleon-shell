pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// SideNoteEditor — a note open inside the Notes Side (it takes the lower area's place): "‹ back" and "delete" over a
// title line and a wrapped, scrolling body. Autosaves 600 ms after typing stops (NotesService.update(id, { text, body }))
// and flushes on back, on close (NotesSide.park) and on destruction. An empty title saves the body's first line as the
// title; both empty is never written over the note. A refused save (fault) keeps the editor open: back shows the [!],
// back again discards the edit. Esc is back (NotesSide's keyFilter lets it through).
FocusScope {
    id: root
    property string itemId: ""
    property var keyFilter: null              // (KeyEvent) -> bool: NotesSide's Ctrl+E / Ctrl+Tab, checked first
    property string fault: ""                 // "[!] …": the store refused the last save (the fields keep the text)
    property string titleText: ""             // the fields' text, kept on the root: children may be gone at destruction
    property string bodyText: ""
    property bool dirty: false
    property bool _loading: false
    property bool _armed: false               // back pressed on a refused save: back again discards
    property SideInk ink: null
    property int _bodyLen: 0
    readonly property var item: NotesService.items.find(n => n.id === root.itemId) ?? null
    property alias titleField: title
    property alias bodyField: body
    property alias backButton: back
    property alias deleteButton: del

    signal backRequested()
    signal deleteRequested()

    // load a note into the fields (the previous one is saved first); the keys go to the body
    function open(id) {
        if (!flush()) return false   // a refused save: stay on that note, its [!] showing, nothing overwritten
        const n = NotesService.items.find(x => x.id === id)
        if (!n) return false
        _loading = true
        itemId = id
        title.text = n.text
        body.text = n.body || ""
        titleText = title.text
        bodyText = body.text
        _loading = false
        dirty = false
        fault = ""
        _armed = false
        _bodyLen = body.text.length
        body.forceActiveFocus()
        body.cursorPosition = body.length
        return true
    }
    // -> true when saved, unchanged or nothing to keep; false when the store refused (fault says so)
    function flush() {
        saveTimer.stop()
        if (!dirty || itemId === "") return true
        const old = item
        if (!old) { dirty = false; return true }
        const p = N.editorPatch(titleText, bodyText)
        if (!p || (p.text === old.text && p.body === (old.body || ""))) { dirty = false; return true }
        if (!NotesService.update(itemId, p)) { fault = "[!] " + (NotesService.saveError || qsTr("NOT SAVED")); return false }
        dirty = false
        fault = ""
        _clearDraft()
        return true
    }
    function _clearDraft() { if (Ui.noteSideEditorDraft && Ui.noteSideEditorDraft.id === itemId) Ui.noteSideEditorDraft = null }
    // the panel closes or goes: a refused save is parked in Ui.noteSideEditorDraft (restoreDraft brings it back)
    function park() {
        if (!flush() && itemId !== "") Ui.noteSideEditorDraft = { id: itemId, title: titleText, body: bodyText }
    }
    // reopen a parked refused edit: the note with its unsaved text, dirty, the [!] showing -> true when taken
    function restoreDraft(d) {
        if (!d || !open(d.id)) return false
        _loading = true
        title.text = d.title
        body.text = d.body
        titleText = d.title
        bodyText = d.body
        _loading = false
        dirty = true
        fault = "[!] " + (NotesService.saveError || qsTr("NOT SAVED"))
        return true
    }
    function leave() {
        if (flush() || _armed) { dirty = false; _clearDraft(); backRequested() }
        else _armed = true
    }
    function edited() {
        if (_loading) return
        titleText = title.text
        bodyText = body.text
        dirty = true
        _armed = false
        saveTimer.restart()
    }
    Component.onDestruction: park()
    Keys.onPressed: e => {
        if (root.keyFilter && root.keyFilter(e)) e.accepted = true
        else if (e.key === Qt.Key_Escape) { root.leave(); e.accepted = true }
    }
    Timer { id: saveTimer; interval: 600; onTriggered: root.flush() }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                Layout.preferredWidth: back.implicitWidth + 14; Layout.preferredHeight: 22; radius: Theme.corner(5)
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                border.width: 1; border.color: Theme.hairline
                LauncherLabel {
                    id: back
                    anchors.centerIn: parent
                    text: "‹ " + qsTr("back")
                    color: Theme.text
                    font.pixelSize: Theme.sizeSm
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Back to the notes")
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.leave() }
            }
            SideTag { Layout.fillWidth: true; src: root.item ? root.item.src || null : null }
            Item { Layout.fillWidth: true; visible: !root.item || !root.item.src }
            Rectangle {
                Layout.preferredWidth: del.implicitWidth + 14; Layout.preferredHeight: 22; radius: Theme.corner(5)
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                border.width: 1; border.color: Theme.hairline
                LauncherLabel {
                    id: del
                    anchors.centerIn: parent
                    text: qsTr("delete")
                    color: Theme.textSecondary
                    font.pixelSize: Theme.sizeSm
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Delete this note")
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.deleteRequested() }
            }
        }

        Rectangle {   // the title
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.46)
            border.width: 1
            border.color: title.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
            radius: Theme.corner(8)
            Rectangle { x: 0; y: 6; width: 2; height: parent.height - 12; radius: 1; color: Theme.prismPrimary; opacity: 0.45; visible: !title.activeFocus }
            Rectangle { x: 0; y: 6; width: 2; height: parent.height - 12; radius: 1; color: Theme.signal; visible: title.activeFocus }
            TextInput {
                id: title
                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                selectedTextColor: Theme.text
                selectByMouse: true
                clip: true
                activeFocusOnTab: false
                font { family: Theme.font; pixelSize: Theme.sizeLg; weight: Font.DemiBold }
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Note title")
                onTextChanged: root.edited()
                Keys.onPressed: e => {
                    if (root.keyFilter && root.keyFilter(e)) {}
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Tab || e.key === Qt.Key_Down) { body.forceActiveFocus(); body.cursorPosition = 0 }
                    else return
                    e.accepted = true
                }
                Text {
                    visible: title.text.length === 0
                    text: qsTr("Title")
                    color: Theme.textSecondary
                    font: title.font
                    Accessible.ignored: true
                }
            }
        }

        Rectangle {   // the body
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.46)
            border.width: 1
            border.color: body.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
            radius: Theme.corner(8)
            Rectangle { x: 0; y: 8; width: 2; height: parent.height - 16; radius: 1; color: Theme.prismPrimary; opacity: 0.45; visible: !body.activeFocus }
            Rectangle { x: 0; y: 8; width: 2; height: parent.height - 16; radius: 1; color: Theme.signal; visible: body.activeFocus }
            Flickable {
                id: flick
                anchors { fill: parent; margins: 10 }
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, body.contentHeight)
                boundsBehavior: Flickable.StopAtBounds
                function follow(r) {
                    if (r.y < contentY) contentY = r.y
                    else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height
                }
                TextEdit {
                    id: body
                    width: flick.width
                    height: Math.max(flick.height, contentHeight)
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    color: Theme.text
                    selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                    selectedTextColor: Theme.text
                    selectByMouse: true
                    font { family: Theme.font; pixelSize: Theme.sizeLg }
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Note body")
                    onTextChanged: {
                        root.edited()
                        if (text.length > root._bodyLen && activeFocus && !root._loading && root.ink && root.ink.live) {
                            const r = cursorRectangle, p = mapToItem(root.ink, r.x, r.y)
                            root.ink.caret(p.x, p.y, r.height)
                        }
                        root._bodyLen = text.length
                    }
                    onCursorRectangleChanged: flick.follow(cursorRectangle)
                    Keys.onPressed: e => {
                        if (root.keyFilter && root.keyFilter(e)) e.accepted = true
                        else if (e.key === Qt.Key_Backtab) { title.forceActiveFocus(); e.accepted = true }
                    }
                    Text {
                        visible: body.text.length === 0
                        text: qsTr("Write here")
                        color: Theme.textSecondary
                        font: body.font
                        Accessible.ignored: true
                    }
                }
            }
        }

        LauncherLabel {
            visible: root.fault !== ""
            Layout.fillWidth: true
            text: root.fault
            color: Theme.warning
            font.pixelSize: Theme.sizeSm
            wrapMode: Text.WordWrap
        }
    }
}
