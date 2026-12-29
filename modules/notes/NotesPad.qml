import QtQuick
import qs.services

// NotesPad — a page to write on: plain text that wraps and scrolls, no frame. `source` is the text from
// outside (taken without moving the cursor, as set() does); `edited` says something was typed.
FocusScope {
    id: pad
    property string source: ""
    property alias text: edit.text
    property string hint: ""
    property string name: ""
    readonly property int length: edit.length
    property alias cursorPosition: edit.cursorPosition
    property alias edit: edit
    property var keyFilter: null                 // (event) -> true when the page took the key
    default property alias marks: edit.data      // drawn on the text
    readonly property real textHeight: edit.contentHeight
    property bool _own: false
    signal edited()
    signal leftTop()                             // Up on the first line
    onSourceChanged: pad.set(pad.source)
    function set(t) {
        if (edit.text === t) return
        const c = edit.cursorPosition
        pad._own = true
        edit.text = t
        pad._own = false
        edit.cursorPosition = Math.min(c, edit.length)
    }
    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, edit.implicitHeight + 44)
        boundsBehavior: Flickable.StopAtBounds
        function follow(r) { const y = r.y + edit.y; if (y < contentY + 10) contentY = Math.max(0, y - 10); else if (y + r.height > contentY + height - 30) contentY = y + r.height - height + 30 }
        TextEdit {
            id: edit
            y: 12
            width: flick.width
            height: Math.max(flick.height - 44, implicitHeight)
            focus: true
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            selectByMouse: true
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            font { family: Theme.font; pixelSize: Math.round(Theme.sizeLg * 1.25); weight: Font.Light }
            cursorDelegate: Rectangle { width: 1.5; color: Theme.signal; visible: edit.activeFocus }
            Accessible.role: Accessible.EditableText
            Accessible.multiLine: true
            Accessible.name: pad.name
            onTextChanged: if (!pad._own) pad.edited()
            onCursorRectangleChanged: flick.follow(cursorRectangle)
            Keys.onPressed: e => {
                if (pad.keyFilter && pad.keyFilter(e)) e.accepted = true
                else if (e.key === Qt.Key_Up && !(e.modifiers & Qt.ShiftModifier) && edit.cursorRectangle.y < edit.cursorRectangle.height * 0.5) { pad.leftTop(); e.accepted = true }
            }
            NotesText { visible: edit.text === ""; font: edit.font; color: Theme.textSecondary; text: pad.hint; Accessible.ignored: true }
        }
    }
}
