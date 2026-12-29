import QtQuick
import qs.services
import "../inkwell"
import "../../services/notes/NotesLogic.js" as N
import "../../services/notes/NotesPhrase.js" as P

// NotesSheet — one note, open: its title, where it belongs, and a page to write on. Saved 600 ms after the typing stops, when it is
// left, and when the notes close. A title left empty takes the first line of the page; both empty is never written over the note.
// Under the page: what it is joined to (NotesTies); [[another note]] in the text joins too (NotesLinks). A refused save keeps the words and says "[!]"; leaving again then drops them. At a close they wait in Ui.noteSideEditorDraft.
FocusScope {
    id: sheet
    required property var book
    property bool wide: false                    // beside the list: no way back, no close
    property var keyFilter: null                 // (event) -> true when the page took the key
    property string itemId: ""
    property string fault: ""
    property string titleText: ""                // kept here: the fields may be gone at destruction
    property string bodyText: ""
    property bool dirty: false
    property string calledAs: ""                 // its title when it was opened: the [[ ]] that name it follow when it is left
    property color ink: Theme.base
    property bool _loading: false
    property bool _armed: false
    readonly property var item: NotesService.items.find(n => n.id === sheet.itemId) ?? null
    property alias titleField: title
    property alias bodyField: body
    property alias ties: tied
    property alias links: links
    property alias placing: placing
    signal leaveAsked()
    signal closeAsked()
    signal dropAsked()
    signal openAsked(string id)
    signal joined(string id)
    signal parted(string id)

    function _fill(id, t, b) {
        sheet._loading = true
        sheet.itemId = id
        title.text = t
        body.set(b)
        sheet.titleText = t
        sheet.bodyText = b
        sheet._loading = false
        sheet.fault = ""
        sheet._armed = false
        body.cursorPosition = body.length
    }
    function open(id) {                          // false: the last one could not be saved, so it stays
        if (!sheet.flush()) return false
        sheet.settle()
        const n = NotesService.items.find(x => x.id === id)
        if (!n) return false
        placing.visible = false
        sheet.calledAs = n.text
        sheet._fill(id, n.text, n.body || "")
        sheet.dirty = false
        return true
    }
    function focusPage() { body.forceActiveFocus() }
    function settle() { const n = sheet.item, was = sheet.calledAs; if (n && was !== "" && n.text !== was) { sheet.calledAs = n.text; sheet.book.renamed(was, n.text) } }
    function refresh() {                         // the text was changed from outside (a cut, an undo): only when nothing typed waits
        const n = sheet.item
        if (!n || sheet.dirty || sheet._loading || (n.text === sheet.titleText && (n.body || "") === sheet.bodyText)) return
        const c = body.cursorPosition
        sheet._fill(n.id, n.text, n.body || "")
        body.cursorPosition = Math.min(c, body.length)
    }
    onItemChanged: Qt.callLater(sheet.refresh)
    function clear() { sheet.settle(); sheet.calledAs = ""; sheet._fill("", "", ""); sheet.dirty = false }
    // -> true when saved, unchanged or nothing to keep
    function flush() {
        saveTimer.stop()
        if (!sheet.dirty || sheet.itemId === "") return true
        const old = sheet.item, p = old ? N.editorPatch(sheet.titleText, sheet.bodyText) : null
        if (!p || (p.text === old.text && p.body === (old.body || ""))) { sheet.dirty = false; return true }
        if (!NotesService.update(sheet.itemId, p)) { sheet.fault = P.plain("[!] " + (NotesService.saveError || qsTr("Not saved"))); return false }
        sheet.dirty = false
        sheet.fault = ""
        sheet._clearDraft()
        return true
    }
    function _clearDraft() { if (Ui.noteSideEditorDraft && Ui.noteSideEditorDraft.id === sheet.itemId) Ui.noteSideEditorDraft = null }
    function park() { if (sheet.flush()) sheet.settle(); else if (sheet.itemId !== "") Ui.noteSideEditorDraft = { id: sheet.itemId, title: sheet.titleText, body: sheet.bodyText } }
    function restoreDraft(d) {
        if (!d || !sheet.open(d.id)) return false
        sheet._fill(d.id, d.title, d.body)
        sheet.dirty = true
        sheet.fault = P.plain("[!] " + (NotesService.saveError || qsTr("Not saved")))
        return true
    }
    function mayLeave() {                        // a refused save: the first try says so, the second drops the words
        if (sheet.flush()) return true
        if (!sheet._armed) { sheet._armed = true; return false }
        sheet.dirty = false
        sheet._clearDraft()
        return true
    }
    function _edited() {
        if (sheet._loading) return
        sheet.titleText = title.text
        sheet.bodyText = body.text
        sheet.dirty = true
        sheet._armed = false
        saveTimer.restart()
    }
    Component.onDestruction: sheet.park()
    Timer { id: saveTimer; interval: 600; onTriggered: sheet.flush() }

    InkwellButton { x: -12; visible: !sheet.wide; icon: "chevron"; turn: 90; label: qsTr("Back to the list"); onPicked: sheet.leaveAsked() }
    Row {
        anchors { right: parent.right; rightMargin: -8 }
        visible: sheet.item !== null
        InkwellButton { icon: "pin"; on: !!sheet.item && sheet.item.pinned; label: sheet.item && sheet.item.pinned ? qsTr("Unpin") : qsTr("Pin to the top"); onPicked: sheet.book.pin(sheet.itemId) }
        InkwellButton { icon: sheet.item && sheet.item.kind === "todo" ? "lines" : "ring"; label: sheet.item && sheet.item.kind === "todo" ? qsTr("Make it a note") : qsTr("Make it a to-do"); onPicked: sheet.book.swapKind(sheet.itemId) }
        InkwellButton { icon: "bin"; label: qsTr("Delete"); onPicked: sheet.dropAsked() }
        InkwellButton { visible: !sheet.wide; icon: "close"; label: qsTr("Close"); onPicked: sheet.closeAsked() }
    }
    TextEdit {
        id: title
        y: 48
        width: parent.width
        wrapMode: TextEdit.Wrap
        textFormat: TextEdit.PlainText
        selectByMouse: true
        color: Theme.text
        selectionColor: Theme.signal
        selectedTextColor: Theme.base
        font { family: Theme.fontDisplay; pixelSize: Math.round(Theme.sizeXl * 1.5); weight: Font.ExtraLight }
        cursorDelegate: Rectangle { width: 1.5; color: Theme.signal; visible: title.activeFocus }
        Accessible.role: Accessible.EditableText
        Accessible.name: qsTr("Title")
        onTextChanged: {
            if (text.indexOf("\n") >= 0) { const c = cursorPosition; text = text.replace(/\n+/g, " "); cursorPosition = Math.min(c, length); return }
            sheet._edited()
        }
        Keys.onPressed: e => {
            const down = e.key === Qt.Key_Down && cursorRectangle.y + cursorRectangle.height * 1.5 > contentHeight
            if (sheet.keyFilter && sheet.keyFilter(e)) { e.accepted = true; return }
            if (e.key !== Qt.Key_Return && e.key !== Qt.Key_Enter && e.key !== Qt.Key_Tab && !down) return
            body.forceActiveFocus(); body.cursorPosition = 0
            e.accepted = true
        }
        NotesText { visible: title.text === ""; font: title.font; color: Theme.textSecondary; text: qsTr("Title"); Accessible.ignored: true }
    }
    Row {
        id: meta
        anchors { left: parent.left; right: parent.right; top: title.bottom; topMargin: 8 }
        readonly property var n: sheet.item
        readonly property string src: meta.n && meta.n.src ? N.srcLabel(meta.n.src) : ""
        NotesText {
            id: what
            role: "sub"
            text: sheet.fault !== "" ? sheet.fault : !meta.n ? "" : (meta.n.kind === "todo" ? (meta.n.done ? qsTr("Done") : qsTr("To-do")) : qsTr("Note"))
                + (meta.n.day ? ", " + P.when(meta.n.day, P.clockOf(meta.n.remindAt), meta.n.repeat, sheet.book.now) : "") + " "
            color: sheet.fault !== "" ? Theme.warning : Theme.textSecondary
        }
        NotesText {                              // its place: a click moves it
            id: spot
            visible: sheet.fault === "" && meta.n !== null
            role: "sub"
            text: qsTr("in %1").arg(NotesVault.nameOf(NotesVault.placeOf(sheet.itemId))) + (meta.src !== "" ? ", " : "")
            color: spotArea.containsMouse || placing.visible ? Theme.text : Theme.textSecondary
            font.underline: spotArea.containsMouse
            MouseArea {
                id: spotArea; anchors { fill: parent; topMargin: -4; bottomMargin: -4 } hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Move to another place"); Accessible.onPressAction: placing.visible = !placing.visible
                onClicked: placing.visible = !placing.visible
            }
        }
        NotesText {
            visible: sheet.fault === "" && meta.src !== ""
            role: "sub"
            width: Math.min(implicitWidth, meta.width - what.width - spot.width)
            text: qsTr("made with %1").arg(meta.src)
            font.underline: srcArea.containsMouse
            MouseArea {
                id: srcArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Link; Accessible.name: qsTr("Go to %1").arg(meta.src); Accessible.onPressAction: act()
                function act() { if (meta.n) NotesService.focusSrc(meta.n.src) }
                onClicked: act()
            }
        }
    }
    NotesPad {
        id: body
        anchors { left: parent.left; right: parent.right; top: meta.bottom; topMargin: 6 }
        height: sheet.height - y - (under.visible ? under.height + 10 : 0)
        focus: true
        keyFilter: e => links.key(e) || (sheet.keyFilter ? sheet.keyFilter(e) : false)
        hint: qsTr("Keep writing")
        name: qsTr("Note")
        onEdited: sheet._edited()
        onLeftTop: { title.forceActiveFocus(); title.cursorPosition = title.length }
        NotesLinks { id: links; edit: body.edit; selfId: sheet.itemId; ink: sheet.ink; onOpened: id => sheet.openAsked(id); onLinked: sheet.flush() }
    }
    Flickable {                                  // what it is joined to, at the foot; a long list scrolls
        id: under
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        visible: sheet.itemId !== "" && !!sheet.book.web.near[sheet.itemId]
        height: Math.min(tied.implicitHeight, sheet.height * 0.46)
        contentWidth: width; contentHeight: tied.implicitHeight
        interactive: contentHeight > height
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds
        NotesTies { id: tied; width: under.width; book: sheet.book; selfId: sheet.itemId; ink: sheet.ink; onOpened: id => sheet.openAsked(id); onJoined: id => sheet.joined(id); onParted: id => sheet.parted(id) }
    }
    NotesPick {
        id: placing
        visible: false
        ink: sheet.ink
        x: Math.min(spot.x, sheet.width - width); y: meta.y + meta.height + 6
        options: NotesVault.places.map(p => ({ id: p.id, text: p.name }))
        onChosen: id => { placing.visible = false; sheet.book.toPlace(sheet.itemId, id) }
    }
}
