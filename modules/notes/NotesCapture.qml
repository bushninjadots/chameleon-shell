pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "../../services/notes/NotesLogic.js" as N

// NotesCapture — the quick capture (Super+Shift+T, the bar's notes module): a compact one-line box in the Notes Side's
// frame, at the top edge of the window that was focused when it opened, on that window's free side (NotesSideFrame with
// compactH: the same tracking, ink line crawl and unfold; no window or one that is lost: the screen's top-right corner).
// Header "CAPTURE → app · title". Enter saves a line (Tab first: a to-do) tagged with that window; the typed glyphs fly
// into the ink line, NotesService's answer holds ~600 ms and the box folds back into the line (folded()). A refused
// save keeps the text and shows the "[!]" fault. Shift+Enter hands the text to the stage. Esc closes.
// Closed any other way with text still in the field (Esc, a click outside, another panel): the text waits in
// Ui.noteCaptureDraft and comes back on the next open. NotesCaptureWindow hosts it (offscreen checks load it bare).
FocusScope {
    id: win
    required property var screenRect                   // the free area on the screen (NotesCaptureWindow's insets)
    property real originX: 0
    property real originY: 0
    property int monitorId: -1
    property alias frame: frame
    property alias text: field.text
    property alias field: field
    property bool todo: false                          // Tab armed: Enter stores a to-do
    property string message: ""                        // NotesService.capture's answer
    property bool fault: false
    property bool saved: false
    property bool handedOff: false                     // Shift+Enter gave the text to the stage
    property int _len: 0
    property double parseNow: Date.now()
    readonly property var parsed: N.parseCapture(field.text, todo ? "todo" : "note", parseNow)
    readonly property var src: N.cleanSrc(frame.targetWin)
    signal folded()                                    // the box has folded back into the line: its window may go

    function close() { Ui.noteCaptureOpen = false }
    function begin() {   // a fresh open (or a reopen while it folds): nothing saved, the parked draft back
        parseNow = Date.now()
        closeTimer.stop()
        saved = false; handedOff = false; fault = false; todo = false; message = ""
        field.text = Ui.noteCaptureDraft
        Ui.noteCaptureDraft = ""
        field.cursorPosition = field.length
        Qt.callLater(() => field.forceActiveFocus())
    }
    function submit() {
        if (saved || !frame.ready || field.text.trim() === "") return   // not ready: the window's first snapshot has not come, so no tag yet; the text stays
        const r = NotesService.capture(field.text, todo ? "todo" : "note", src)
        message = r.message
        fault = !r.ok
        if (!r.ok) return                       // keep the text: the user can fix it or retry
        saved = true
        sendOff()
        closeTimer.start()
    }
    function sendOff() {   // the typed glyphs fly into the ink line
        const g = frame.grains
        if (!g.live) return
        const p = field.mapToItem(g, field.positionToRectangle(0).x, 0), w = Math.min(field.width, field.contentWidth)   // from where the first glyph is drawn (a long line scrolls left)
        g.flight({ x: p.x, y: p.y, w: w, h: field.height }, field.text, field.font, frame.edgeX + 1 - g.x - (p.x + w / 2), 0)
    }
    function toStage() {
        if (saved) return
        handedOff = true
        Ui.noteDraft = Ui.noteDraft.trim() !== "" ? Ui.noteDraft + " " + field.text : field.text   // never over a stage draft
        Ui.noteCaptureOpen = false
        Ui.notesOpen = true
    }
    function park() { if (!saved && !handedOff && field.text.trim() !== "") Ui.noteCaptureDraft = field.text }

    Timer {   // a reading hold for the confirmation, not motion: stays 600 ms under reduced motion too
        id: closeTimer
        interval: 600
        onTriggered: win.close()
    }
    Connections {
        target: Ui
        function onNoteCaptureOpenChanged() { if (Ui.noteCaptureOpen) win.begin(); else win.park() }
    }
    Component.onCompleted: if (Ui.noteCaptureOpen) begin()
    Timer { interval: 60000; repeat: true; running: Ui.noteCaptureOpen; onTriggered: win.parseNow = Date.now() }

    NotesSideFrame {
        id: frame
        anchors.fill: parent
        focus: true
        open: Ui.noteCaptureOpen
        compactH: box.implicitHeight + frame.chromeH
        headerText: win.src ? qsTr("CAPTURE → %1").arg(N.srcLabel(win.src)) : qsTr("CAPTURE")
        screenRect: win.screenRect
        originX: win.originX
        originY: win.originY
        monitorId: win.monitorId
        onDismissRequested: win.close()
        onClosed: win.folded()

        Connections {   // the field sits in a panel that is hidden while the ink crawls: take the keys the moment it shows
            target: frame
            function onUnfoldTChanged() { if (frame.unfoldT > 0 && frame.open && !win.saved && !field.activeFocus) field.forceActiveFocus() }
        }

        ColumnLayout {
            id: box
            anchors { left: parent.left; right: parent.right; top: parent.top }
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {   // the to-do box: lit while Tab has armed it
                    visible: win.todo || win.parsed.kind === "todo"
                    text: "[ ]"
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.sizeLg
                }
                TextInput {
                    id: field
                    Layout.fillWidth: true
                    focus: true
                    activeFocusOnTab: false
                    readOnly: win.saved
                    clip: true
                    color: Theme.text
                    selectionColor: Theme.signal
                    selectedTextColor: Theme.base
                    font.family: Theme.fontDisplay
                    font.pixelSize: Theme.sizeXl
                    opacity: win.saved && !Theme.reducedMotion ? 0 : 1   // the glyphs left as ink; the answer below stays
                    Behavior on opacity { NumberAnimation { duration: Theme.animMs(160) } }
                    Accessible.role: Accessible.EditableText
                    Accessible.name: qsTr("Quick note")
                    onTextChanged: {
                        win.parseNow = Date.now()
                        if (text.trim() === "") win.todo = false
                        if (win.fault) { win.fault = false; win.message = "" }
                        if (text.length > win._len && activeFocus && !win.saved && frame.grains.live) {   // a few grains per key
                            const r = cursorRectangle, p = mapToItem(frame.grains, r.x, r.y)
                            frame.grains.caret(p.x, p.y, r.height)
                        }
                        win._len = text.length
                    }
                    Keys.onPressed: event => {
                        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                        if (enter && (event.modifiers & Qt.ShiftModifier)) win.toStage()
                        else if (enter) win.submit()
                        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) { if (text.trim() !== "" && !win.saved) win.todo = !win.todo }
                        else if (event.key === Qt.Key_Escape) win.close()
                        else return
                        event.accepted = true
                    }
                    Text {
                        visible: !field.text && !win.saved
                        text: qsTr("jot a line…")
                        color: Theme.muted
                        font: field.font
                    }
                }
            }

            BentoLabel {   // live: what Enter will do (or why it can't), then the saved answer
                Layout.fillWidth: true
                text: win.saved || win.fault ? win.message
                    : win.parsed.hint.indexOf("[!]") === 0 ? win.parsed.hint   // the latest typing wins over an old saveError
                    : NotesService.saveError ? "[!] " + NotesService.saveError
                    : win.parsed.hint || qsTr("ENTER SAVES · @FRI 14:30 DATES IT")
                color: text.indexOf("[!]") === 0 ? Theme.warning : win.saved ? Theme.text : Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                elide: Text.ElideRight
            }

            KeyHints {
                Layout.fillWidth: true
                hints: [{ k: "⏎", t: qsTr("save") }, { k: "Tab", t: qsTr("to-do") }, { k: "⇧⏎", t: qsTr("notes") }, { k: "Esc", t: qsTr("close") }]
            }
        }
    }
}
