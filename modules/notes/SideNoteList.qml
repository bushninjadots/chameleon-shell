pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// SideNoteList — the Notes Side's NOTES mode (NotesSide hosts it): a "+ New note · Enter" field (Enter makes a note
// whose title is the typed text, tagged with the window the panel sits beside; "@fri" dates it like a to-do) over the
// notes, the current window's first (NotesLogic.windowFirst), then newest first: title, first body line, window tag.
// Click or Enter opens a note (openRequested); Delete removes the selected one (removeRequested; NotesSide keeps the
// undo). While an undo is on offer ("NOTE DELETED · CTRL+Z UNDO", undoOffer) Ctrl+Z or a click on that line asks for
// it back (undoRequested). Keys: Down enters the list, Up on the first row returns to the field, Tab / Shift+Tab →
// scratch / field, a printable key types into the field. Esc, Ctrl+E and Ctrl+Tab go to NotesSide (keyFilter).
// Theme.signal marks the selection only.
FocusScope {
    id: root
    property var winTag: null                 // N.cleanSrc of the window the panel sits beside (new notes get it; its notes come first)
    property var keyFilter: null              // (KeyEvent) -> bool: NotesSide's Esc / Ctrl+E / Ctrl+Tab, checked first
    property bool undoOffer: false
    property string selectedId: ""
    property int lastIdx: -1
    property string message: ""               // the last refusal from NotesService.capture ("[!] …")
    property string typed: ""                 // field.text, kept on the root: children may be gone at destruction
    readonly property int rowH: 40
    readonly property var rows: N.windowFirst(N.ofKind(NotesService.items, "note"), winTag)
    readonly property int curIdx: rows.findIndex(r => r.id === selectedId)
    readonly property bool listFocused: list.activeFocus
    property alias field: field
    property alias view: list
    property alias undoLine: undoLine

    signal openRequested(string id)
    signal removeRequested(string id)
    signal undoRequested()
    signal toScratch()

    // put text into the new-note field (a parked draft whose note is gone): after what is already typed there, never over it
    function adopt(t) {
        if (t === "") return false
        field.text = field.text === "" ? t : field.text + " " + t
        field.cursorPosition = field.length
        return true
    }

    function focusField() { field.forceActiveFocus() }
    function select(i) {
        if (!rows.length) { selectedId = ""; lastIdx = -1; return }
        i = Math.max(0, Math.min(rows.length - 1, i))
        selectedId = rows[i].id
        lastIdx = i
        list.positionViewAtIndex(i, ListView.Contain)
    }
    function enter() { if (!rows.length) return false; if (curIdx < 0) select(0); list.forceActiveFocus(); return true }
    function firstLine(n) { return (n.body || "").split("\n").map(l => l.trim()).find(l => l !== "") || "" }
    function submit() {
        if (field.text.trim() === "") return
        const r = NotesService.capture(field.text, "note", winTag)
        if (!r.ok) { message = r.message; return }   // keep the text: fix it or retry
        field.text = ""
        if (r.id) { selectedId = r.id; lastIdx = rows.findIndex(n => n.id === r.id); list.positionViewAtBeginning() }
    }
    // the selected row went: the selection stays at the same place
    onRowsChanged: Qt.callLater(() => { if (selectedId !== "" && curIdx < 0) select(lastIdx) })

    function listKey(e) {
        const ctrl = e.modifiers & (Qt.ControlModifier | Qt.AltModifier)
        const cur = curIdx >= 0 ? rows[curIdx] : null
        if (e.key === Qt.Key_Up) { if (curIdx <= 0) focusField(); else select(curIdx - 1) }
        else if (e.key === Qt.Key_Down) select(curIdx + 1)
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !ctrl) { if (cur) openRequested(cur.id) }
        else if (e.key === Qt.Key_Delete) { if (cur) removeRequested(cur.id) }
        else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier) && undoOffer) undoRequested()
        else if (e.key === Qt.Key_Tab) toScratch()
        else if (e.key === Qt.Key_Backtab) focusField()
        else if (e.text !== "" && e.text.charCodeAt(0) >= 32 && e.text.charCodeAt(0) !== 127 && !ctrl) { focusField(); field.insert(field.cursorPosition, e.text) }
        else return false
        return true
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        Rectangle {   // the new-note field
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
                Accessible.name: qsTr("Add a note")
                onTextChanged: { root.typed = text; root.message = "" }
                Keys.onPressed: e => {
                    const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                    if (root.keyFilter && root.keyFilter(e)) {}
                    else if (enter) root.submit()
                    else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier) && root.undoOffer) root.undoRequested()
                    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) root.toScratch()
                    else if (e.key === Qt.Key_Down) root.enter()
                    else return
                    e.accepted = true
                }
                Text {
                    visible: field.text.length === 0
                    text: qsTr("New note · Enter")
                    color: Theme.textSecondary
                    font: field.font
                    elide: Text.ElideRight
                    width: field.width
                    Accessible.ignored: true
                }
            }
        }

        LauncherLabel {   // why Enter refused
            visible: root.message !== ""
            Layout.fillWidth: true
            text: root.message
            color: Theme.warning
            font.pixelSize: Theme.sizeSm
            wrapMode: Text.WordWrap
        }

        LauncherLabel {   // the undo offer: Ctrl+Z, or a click
            id: undoLine
            visible: root.undoOffer
            Layout.fillWidth: true
            text: qsTr("NOTE DELETED · CTRL+Z UNDO")
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeSm
            Accessible.role: Accessible.Button
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.undoRequested() }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            focus: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.rows
            Accessible.role: Accessible.List
            Accessible.name: qsTr("Notes")
            Keys.onPressed: e => { if (root.listKey(e)) e.accepted = true }

            delegate: Item {
                id: row
                required property var modelData
                property alias tagItem: tag
                readonly property bool selected: root.listFocused && modelData.id === root.selectedId
                readonly property string first: root.firstLine(modelData)
                width: list.width
                height: root.rowH + (first !== "" ? 16 : 0) + (tag.visible ? 16 : 0)
                Accessible.role: Accessible.ListItem
                Accessible.name: modelData.text
                Accessible.selected: selected

                Rectangle {   // the selection marker
                    visible: row.selected
                    width: 3; height: parent.height - 12; y: 6
                    color: Theme.signal
                    Accessible.ignored: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { list.forceActiveFocus(); root.selectedId = row.modelData.id; root.lastIdx = root.curIdx; root.openRequested(row.modelData.id) }
                }
                Column {
                    anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text {
                        width: parent.width
                        textFormat: Text.PlainText
                        text: row.modelData.text || ""
                        color: Theme.text
                        elide: Text.ElideRight
                        font { family: Theme.font; pixelSize: Theme.sizeLg; weight: row.selected ? Font.DemiBold : Font.Normal }
                    }
                    Text {
                        visible: row.first !== ""
                        width: parent.width
                        textFormat: Text.PlainText
                        text: row.first
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                        font { family: Theme.font; pixelSize: Theme.sizeMd }
                    }
                    SideTag { id: tag; width: parent.width; src: row.modelData.src || null }
                }
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline; Accessible.ignored: true }
            }

            LauncherLabel {
                visible: root.rows.length === 0
                x: 12; y: 10
                text: qsTr("No notes yet")
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeMd
                font.weight: Font.Normal
            }
        }
    }
}
