pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// NotesMargin — the Notes Margin's column (NotesMarginWindow hosts it): the date and "MONTH · N OPEN", MarginWeek (a
// picked day shows that day), MarginList (today's to-dos + scratch, a picked day, or search results while the field has
// text) and the field at the bottom inside the launcher's ink ring (InkformCanvas: the typed word forms in it, its tendril
// reaches the selected row, or the best match while searching), a faint InkformSilk behind (a save kicks it).
// Keys (spec "Keys"): Enter in the field ALWAYS saves (NotesService.capture; Tab first = a to-do, "@fri 14:30" dates it),
// never opens a match. Down / Ctrl+J into the list, where Enter opens the item in the full view (Ui.noteOpenId).
// Ctrl+E or Shift+Enter expands to the full view with the typed text as its draft (Ui.noteDraft). Esc: a typed field
// clears (undoable: Ctrl+Z), else a picked day goes back to today, else closes (dismissRequested).
// Typed text left at a close waits in Ui.noteMarginDraft and returns on the next open.
FocusScope {
    id: margin
    property alias field: field
    property alias list: marginList
    property alias week: week
    property alias fieldBlock: fieldBlock
    property alias ink: ink
    property alias silk: silkField
    property string todayKey: TimeService.dayKey(new Date())   // refreshed at midnight while shown
    property string pickedDay: ""             // a day clicked in the week ("" = today's view)
    property bool todo: false                 // Tab armed: Enter stores a to-do
    property string message: ""               // NotesService.capture's last answer
    property bool fault: false
    property bool inList: false               // keyboard in the list (Down) vs the field
    property bool handedOff: false            // Ctrl+E gave the text to the full view, or a row opened there: nothing to park
    property string typed: ""                 // field.text, kept on the root: children may be gone at destruction
    readonly property var parsed: N.parseCapture(field.text, todo ? "todo" : "line", Date.now())
    readonly property var header: N.marginHeader(todayKey)   // English tables like the rows' day labels, not the locale
    readonly property string headerDay: header.day
    readonly property string headerSub: qsTr("%1 · %2 OPEN").arg(header.month).arg(String(NotesService.openTodos).padStart(2, "0"))
    // for the ink: the visible rows' centres in this item's coordinates, and the selected (or best: row 0) one
    readonly property var rowYs: marginList.visRowYs.map(y => y + content.y + marginList.y)
    readonly property int selectedRowIndex: marginList.visSelIdx
    readonly property string status: fault ? message
        : parsed.hint.indexOf("[!]") === 0 ? parsed.hint
        : NotesService.saveError ? "[!] " + NotesService.saveError
        : message || parsed.hint || qsTr("⏎ SAVES · TAB TO-DO · @FRI 14:30 DATES IT")
    signal dismissRequested()

    function focusField() { inList = false; field.forceActiveFocus() }
    function clearField() { field.selectAll(); field.remove(0, field.length) }   // not text = "": that wipes the undo history
    function enterList() { if (marginList.enter()) inList = true }
    function pickDay(day) { pickedDay = pickedDay === day ? "" : day }
    function refreshToday() { todayKey = TimeService.dayKey(new Date()); midnight.interval = N.msToMidnight(Date.now()) + 500 }
    function submit() {
        if (field.text.trim() === "") return
        const r = NotesService.capture(field.text, todo ? "todo" : "line")
        if (!r.ok) { message = r.message; fault = true; return }   // keep the text: fix it or retry
        clearField()
        todo = false
        message = r.message
        silkField.kick(1)
    }
    function expand() {   // the full view, carrying the typed text as its draft (never over a draft already waiting)
        const t = field.text
        if (t.trim() !== "") { Ui.noteDraft = Ui.noteDraft.trim() !== "" ? Ui.noteDraft + " " + t : t; handedOff = true }
        Ui.notesOpen = true
    }
    function openItem(id) { handedOff = true; Ui.noteOpenId = id; Ui.notesOpen = true }   // the query was a search: not parked
    function expandKey(e) {
        return (e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_E
    }
    // -> true when handled (the caller accepts the event)
    function fieldKey(e) {
        const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
        if (expandKey(e) || (enter && (e.modifiers & Qt.ShiftModifier))) expand()
        else if (enter) submit()
        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { if (field.text.trim() !== "") todo = !todo }
        else if (e.key === Qt.Key_Down || ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_J)) enterList()
        else if (e.key === Qt.Key_Escape) { if (field.text !== "") clearField(); else if (pickedDay !== "") pickedDay = ""; else dismissRequested() }
        else return false
        return true
    }

    readonly property bool shown: visible && !!Window.window && Window.window.visible
    onShownChanged: if (shown) refreshToday()
    Timer { id: midnight; interval: 60000; repeat: true; running: margin.shown; onTriggered: margin.refreshToday() }   // a clock, not motion
    Component.onCompleted: {
        refreshToday()
        if (Ui.noteMarginDraft !== "") { field.text = Ui.noteMarginDraft; Ui.noteMarginDraft = ""; field.cursorPosition = field.length }
        Qt.callLater(margin.focusField)
    }
    Component.onDestruction: if (!handedOff && typed.trim() !== "") Ui.noteMarginDraft = typed   // closed without Enter

    Keys.onPressed: e => { if (margin.expandKey(e)) { e.accepted = true; margin.expand() } }   // Ctrl+E from the list

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Hypr.blurEnabled ? Math.max(0.62, Theme.hudScrimAlpha) : 0.9)
        border.width: 1
        border.color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, Theme.hairline.a * 0.7)
        MouseArea { anchors.fill: parent }   // clicks on the column stay in it
    }
    // both gate themselves on shown && !Theme.reducedMotion (the silk hides, the ink's ring stays still)
    InkformSilk { id: silkField; anchors.fill: parent; shown: margin.shown; query: field.text; opacity: 0.3 }
    InkformCanvas {   // the launcher's ink in the column: the ring around the field, the tendril up to the rows' right ends
        id: ink
        readonly property real blockY: content.y + fieldBlock.y
        anchors.fill: parent
        query: field.text
        scrollOffset: Math.max(0, field.contentWidth - field.width)
        editCursor: field.cursorPosition
        activeItem: null
        ringCx: Math.max(ink.ringR + 8, content.x + fieldRow.x + ink.ringR * 0.75)   // the word starts inside the ring
        ringCy: ink.blockY + fieldRow.y + fieldRow.height / 2
        ringR: Math.min(fieldBlock.height * 0.44, ink.width * 0.3)
        wordX: content.x + fieldRow.x + field.x
        wordY: ink.blockY + fieldRow.y
        wordH: fieldRow.height
        wordFontFamily: Theme.fontDisplay
        wordFontSize: field.font.pixelSize
        iconSize: 40
        iconX: content.x + fieldRow.x + fieldRow.width - ink.iconSize / 2   // the word's tendrils leave from the field's end
        iconY: ink.ringCy
        rowYs: margin.rowYs
        rowStartX: ink.width - 10   // the rows' right ends, in the column's padding
        selectedRowIndex: margin.selectedRowIndex
    }

    ColumnLayout {
        id: content
        anchors { fill: parent; leftMargin: 18; rightMargin: 18; topMargin: 16; bottomMargin: 12 }
        spacing: 10

        Column {   // the date in display type, then the month and the open count
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: margin.headerDay
                textFormat: Text.PlainText
                color: Theme.text
                font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl * 2; weight: Font.Medium; letterSpacing: -0.6 }
                Accessible.role: Accessible.Heading
                Accessible.name: margin.header.spoken
            }
            LauncherLabel { text: margin.headerSub; color: Theme.hudMuted; font.pixelSize: Theme.sizeRead }
        }

        MarginWeek {
            id: week
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            today: margin.todayKey
            selected: margin.pickedDay
            onDayClicked: day => margin.pickDay(day)
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }

        MarginList {
            id: marginList
            Layout.fillWidth: true
            Layout.fillHeight: true
            today: margin.todayKey
            day: margin.pickedDay
            query: field.text
            onBackToField: margin.focusField()
            onTypeToField: text => field.insert(field.cursorPosition, text)
            onListFocusedChanged: if (listFocused) margin.inList = true   // a click on a row lands in the list too
            onOpenItem: itemId => margin.openItem(itemId)
        }

        Item {   // the field, with room above and below for the ink ring
            id: fieldBlock
            Layout.fillWidth: true
            Layout.preferredHeight: 150

            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }

            RowLayout {
                id: fieldRow
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: -8; leftMargin: 14; rightMargin: 14 }
                height: 44
                spacing: 8
                LauncherLabel { visible: margin.todo || margin.parsed.kind === "todo"; text: "[ ]"; color: Theme.text; font.pixelSize: Theme.sizeLg }
                TextInput {
                    id: field
                    Layout.fillWidth: true
                    color: Theme.text
                    selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                    selectedTextColor: Theme.text
                    clip: true
                    activeFocusOnTab: false
                    font { family: Theme.fontDisplay; pixelSize: Math.round(Theme.sizeXl * 1.5); weight: Font.Medium; letterSpacing: -0.5 }
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Jot or search notes")
                    Accessible.description: margin.status
                    onTextChanged: {
                        margin.typed = text
                        if (text.trim() === "") margin.todo = false
                        if (margin.message !== "") { margin.message = ""; margin.fault = false }
                    }
                    onActiveFocusChanged: if (activeFocus) margin.inList = false
                    Keys.onPressed: e => { if (margin.fieldKey(e)) e.accepted = true }
                    Text { visible: field.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Jot or find"); color: Theme.hudMuted; font: field.font }
                }
            }

            LauncherLabel {   // live: what Enter will do (or why it can't), then the saved answer
                anchors { left: fieldRow.left; right: fieldRow.right; top: fieldRow.bottom; topMargin: 6 }
                text: margin.status
                color: text.indexOf("[!]") === 0 ? Theme.warning : margin.message !== "" ? Theme.text : Theme.hudMuted
                font.pixelSize: Theme.sizeRead
                elide: Text.ElideRight
            }
        }

        KeyHints {
            Layout.fillWidth: true
            hints: margin.inList
                ? [{ k: "Space", t: qsTr("done") }, { k: "P", t: qsTr("pin") }, { k: "Del", t: qsTr("remove") }].concat(marginList.canOpen ? [{ k: "⏎", t: qsTr("open") }] : [], [{ k: "Esc", t: qsTr("back") }])
                : [{ k: "⏎", t: qsTr("save") }, { k: "Tab", t: qsTr("to-do") }, { k: "↓", t: qsTr("list") }, { k: "Ctrl+E", t: qsTr("full") },
                   { k: "Esc", t: field.text !== "" ? qsTr("clear") : margin.pickedDay !== "" ? qsTr("today") : qsTr("close") }]
        }
    }
}
