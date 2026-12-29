pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../inkwell"
import "../../services/notes/NotesLogic.js" as N
import "../../services/notes/NotesPhrase.js" as P
import "../../services/notes/NotesWeb.js" as W

// NotesCapture — the quick note (Super+Shift+T, the bar's pen): a round mark and one slim line beside the top of the window that
// was focused (NotesTrack; without one, the screen's top right corner). Ready to type in at once. A day or a time at the end of
// the line is understood as written ("ring the dentist friday 14:30", NotesPhrase), and the mark shows it; #home puts it in that place. Enter keeps the line,
// tagged with that window: the words turn to ink and run into the pen on the bar (NotesFly), the line says "Kept" and goes.
// Tab or the mark: a to-do. Up brings back what was written last. Shift+Enter takes the words to the notes. Esc closes; words not
// kept wait in Ui.noteCaptureDraft. A refused line stays, with the reason.
FocusScope {
    id: win
    required property var screenRect
    property alias track: track
    property alias pen: pen
    property alias fly: fly
    property alias field: field
    property alias text: field.text
    property alias panel: panel
    readonly property bool ready: track.ready
    property bool todo: false
    property string message: ""
    property bool fault: false
    property bool saved: false
    property bool handedOff: false               // the words went to the notes
    property bool waiting: false                 // Enter came before the window beside it was known
    property var last: []                        // what was written, newest first
    property int back: -1
    property double now: Date.now()
    property int holdMs: 720                     // how long "Kept" can be read
    readonly property var aimed: W.tag(NotesVault.vault, field.text)            // the line without its #place, and that place
    readonly property string line: win.aimed.text === "" ? field.text : win.aimed.text
    readonly property var parsed: P.read(win.line, win.todo, win.now)
    readonly property bool blank: field.text.trim() === ""
    readonly property real wordsIn: Math.max(0, win.e * 2.5 - 1.5)
    readonly property bool shown: Ui.noteCaptureOpen && track.ready
    property real e: win.shown ? 1 : 0
    Behavior on e { NumberAnimation { duration: Theme.animMs(win.shown ? 200 : 150); easing.type: Easing.OutCubic } }
    signal folded()                              // closed, the line is gone and its ink has landed

    readonly property var rect: N.capturePlacement(track.winRect, win.screenRect, { w: Math.min(win.screenRect.w, 480), h: 64, gap: 14 })

    function close() { Ui.noteCaptureOpen = false }
    function begin() {
        closeTimer.stop()
        win.now = Date.now()
        win.saved = false; win.handedOff = false; win.fault = false; win.todo = false; win.waiting = false; win.message = ""; win.back = -1
        field.text = Ui.noteCaptureDraft
        Ui.noteCaptureDraft = ""
        field.cursorPosition = field.length
        field.forceActiveFocus()
    }
    function submit() {
        if (win.saved || win.blank) return
        if (!track.ready) { win.waiting = true; return }        // kept a moment later, with its window's name
        win.waiting = false
        const p = P.read(win.line, win.todo, Date.now()), to = win.aimed.place, r = NotesService.capture(win.line, win.todo ? "jot-todo" : "jot", track.tag)
        win.fault = !r.ok
        win.message = !r.ok ? P.plain(r.message) : p.day ? qsTr("Kept for %1").arg(P.when(p.day, p.clock, p.repeat, win.now)) : qsTr("Kept")
        if (!r.ok) return
        if (to) NotesVault.move(r.id, to)
        win.saved = true
        win.last = [field.text.trim()].concat(win.last.filter(t => t !== field.text.trim())).slice(0, 20)
        const o = field.mapToItem(win, field.positionToRectangle(0).x, 0)
        fly.pour({ text: field.text, font: field.font, color: field.color, x: Math.max(o.x, field.mapToItem(win, 0, 0).x), y: o.y, w: Math.min(field.width, field.contentWidth), h: field.height },
                 pen.at(win.rect.x + win.rect.w / 2), null)
        closeTimer.start()
    }
    function toNotes() {
        if (win.saved) return
        win.handedOff = true
        if (!win.blank) Ui.noteDraft = (Ui.noteDraft.trim() + " " + field.text).trim()        // never over a line that waits there
        Ui.noteCaptureOpen = false
        Ui.notesSideOpen = true
    }
    function recall(d) {
        const i = win.back + d
        if (i < -1 || i >= win.last.length) return
        const t = i < 0 ? "" : win.last[i]
        field.text = t
        field.cursorPosition = field.length
        win.back = i
    }
    function park() { if (!win.saved && !win.handedOff && !win.blank) Ui.noteCaptureDraft = field.text }
    function settle() { if (!Ui.noteCaptureOpen && win.e === 0 && !fly.busy) win.folded() }

    onEChanged: if (win.e === 0) win.settle()
    onReadyChanged: if (win.ready && win.waiting) win.submit()
    Timer { id: closeTimer; interval: win.holdMs; onTriggered: win.close() }       // time to read, not motion
    Connections { target: Ui; function onNoteCaptureOpenChanged() { if (Ui.noteCaptureOpen) win.begin(); else { win.park(); win.settle() } } }
    Component.onCompleted: if (Ui.noteCaptureOpen) win.begin()
    Timer { interval: 60000; repeat: true; running: Ui.noteCaptureOpen; onTriggered: win.now = Date.now() }

    NotesTrack { id: track; screenRect: win.screenRect; open: Ui.noteCaptureOpen; lingering: win.e > 0 }
    NotesPen { id: pen }

    Item {
        id: panel
        x: win.rect.x; y: win.rect.y
        width: win.rect.w; height: win.rect.h
        opacity: Math.min(1, win.e * 1.6)
        transform: Translate { x: (1 - win.e) * -14 }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; Accessible.ignored: true; onClicked: field.forceActiveFocus() }
        Rectangle {                              // the slim line, sliding out from under the mark
            readonly property color ground: Theme.isLight ? Theme.base : Qt.darker(Theme.base, 1.4)
            x: 5; y: 5
            width: 54 + (panel.width - 59) * win.e; height: 54
            radius: height / 2
            color: Qt.rgba(ground.r, ground.g, ground.b, 0.94)
            border.width: 1.5
            border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.28)
        }
        NotesMark {
            id: mark
            todo: win.todo || (!win.blank && win.parsed.kind === "todo")
            date: !win.blank && win.parsed.day ? P.dateOf(win.parsed.day).getDate() : 0
            clock: win.blank ? "" : win.parsed.clock ?? ""
            onPicked: { win.todo = !win.todo; field.forceActiveFocus() }
        }
        TextInput {
            id: field
            anchors { left: mark.right; leftMargin: 12; right: keys.left; rightMargin: 8 }
            y: 9
            height: 26
            verticalAlignment: TextInput.AlignVCenter
            focus: true
            clip: true
            selectByMouse: true
            readOnly: win.saved
            opacity: win.saved && fly.busy ? 0 : win.wordsIn        // the words themselves are the ink
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            font { family: Theme.font; pixelSize: Math.round(Theme.sizeLg * 1.4); weight: Font.Light }
            cursorDelegate: Rectangle { width: 1.5; color: Theme.signal; visible: field.activeFocus && !win.saved }
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Quick note")
            onTextChanged: { win.now = Date.now(); win.back = -1; if (win.fault) { win.fault = false; win.message = "" } }
            Keys.onPressed: ev => {
                const enter = ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter
                if (enter && (ev.modifiers & Qt.ShiftModifier)) win.toNotes()
                else if (enter) win.submit()
                else if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) { if (!win.saved) win.todo = !win.todo }
                else if (ev.key === Qt.Key_Up) win.recall(1)
                else if (ev.key === Qt.Key_Down) win.recall(-1)
                else if (ev.key === Qt.Key_Escape) win.close()
                else return
                ev.accepted = true
            }
            NotesText { visible: field.text === ""; anchors.verticalCenter: parent.verticalCenter; font: field.font; color: Theme.textSecondary; text: qsTr("Write it down"); Accessible.ignored: true }
        }
        NotesText {
            id: status
            role: "sub"
            anchors { left: field.left; right: field.right }
            y: 35
            opacity: win.wordsIn
            text: win.saved || win.fault ? win.message
                : win.blank ? (NotesService.saveError ? P.plain("[!] " + NotesService.saveError) : win.todo ? qsTr("To-do. Tab makes it a note again") : qsTr("Enter keeps it, Tab makes it a to-do"))
                : win.parsed.error ? P.plain(win.parsed.hint)
                : (win.parsed.kind === "todo" ? qsTr("To-do") : qsTr("Note")) + (win.aimed.place ? qsTr(", in %1").arg(NotesVault.nameOf(win.aimed.place)) : "")
                    + (win.parsed.day ? ", " + P.when(win.parsed.day, win.parsed.clock, win.parsed.repeat, win.now) : track.tag ? qsTr(", with %1").arg(N.srcLabel(track.tag)) : "")
            color: text.indexOf("[!]") === 0 ? Theme.warning : win.saved || win.parsed.day ? Theme.text : Theme.textSecondary
        }
        Row {
            id: keys
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            enabled: !win.saved
            opacity: win.wordsIn
            InkwellButton { activeFocusOnTab: false; icon: "chevron"; turn: -90; label: qsTr("To the notes"); onPicked: win.toNotes() }
            InkwellButton { activeFocusOnTab: false; icon: "close"; label: qsTr("Close"); onPicked: win.close() }
        }
    }
    NotesFly { id: fly; anchors.fill: parent; onBusyChanged: if (!fly.busy) win.settle() }
}
