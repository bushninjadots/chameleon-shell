pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/notes/NotesLogic.js" as N

// NotesPage — the notes: one page of black smoke, no boxes. Narrow (Ui.notesSideOpen) it lies beside the focused window and shows
// the list or one note; wide (Ui.notesOpen) it lies in the middle, the list with a note beside it. It comes out of the pen on the
// bar as ink and goes back into it; opening a note, going back and the change of width are ink too (NotesTurn), and so are a line
// that is kept, ticked or deleted (NotesFly). Everything else is still.
// Esc goes back one step: the open row, the search, the note, the width, the page. Ctrl+E width, Ctrl+F search, Ctrl+Tab the next
// word, Ctrl+Z undo. Nothing typed is lost: the line waits in Ui.noteDraft, a refused note in Ui.noteSideEditorDraft.
FocusScope {
    id: page
    required property var screenRect
    property alias track: track
    property alias book: book
    property alias pane: pane
    property alias sheet: sheet
    property alias turn: turn
    property alias fly: fly
    property alias pen: pen
    property alias panel: panel
    readonly property bool open: Ui.notesOpen || Ui.notesSideOpen
    readonly property bool wantWide: Ui.notesOpen
    property bool wide: false                    // as drawn
    property bool wasNarrow: false               // it was made wide from narrow: Esc makes it narrow again
    property bool shown: false
    property bool begun: false
    property string openId: ""
    property string typed: ""                    // the line, kept here: the field may be gone at destruction
    signal gone()                                // closed, and its last ink has settled

    // ── where it lies: `outer` with the smoke's loose edge, the words inside it ──
    readonly property int pad: 46
    readonly property var outer: {
        const s = page.screenRect, top = Math.max(s.y, s.top), free = Math.max(0, s.y + s.h - top)
        if (!page.wide) return N.sidePlacement(track.winRect, s, { w: Math.min(s.w, 522), gap: -16, minH: 480 })
        const w = Math.min(1200, s.w - 24), h = Math.min(880, free - 16)
        return { x: s.x + (s.w - w) / 2, y: top + (free - h) / 2, w: w, h: h }
    }
    readonly property rect box: Qt.rect(outer.x, outer.y, outer.w, outer.h)
    readonly property bool roomy: page.box.width >= 900         // list and note side by side

    function close() { Ui.notesOpen = false; Ui.notesSideOpen = false }
    function askWide(w) { page.wasNarrow = w; if (w) Ui.notesOpen = true; else Ui.notesSideOpen = true }
    function begin() {
        turn.finish(); fly.finish()
        page.begun = true
        page.shown = false
        page.wasNarrow = false
        page.wide = page.wantWide
        book.begin()
        pane.cur = ""; pane.awayKey = ""
        page.openId = ""
        if (!sheet.dirty) sheet.clear()
        pane.setLine(Ui.noteDraft)
        Ui.noteDraft = ""
        const d = Ui.noteSideEditorDraft
        if (d) {                                 // a note the store refused at the last close
            if (sheet.restoreDraft(d)) page.openId = d.id
            else if (N.draftText(d) !== "") pane.setLine((pane.field.text + " " + N.draftText(d)).trim())      // its note is gone: the words go to the line
            Ui.noteSideEditorDraft = null
        }
        if (!page._openAsked() && page.wide) page.fillWide()
        if (page.openId !== "" && !page.wide) sheet.focusPage(); else pane.focusLine()
        page.reveal()
    }
    function reveal() {
        if (page.shown || !page.begun || !page.open || !track.ready || page.box.width < 100 || page.box.height < 100) return
        page.shown = true
        turn.come(stage, page.box, pen.at(page.box.x + page.box.width / 2))
    }
    function end() {
        if (!page.begun) return
        page.park()
        page.begun = false
        fly.finish()
        if (page.shown) turn.go(stage, page.box, pen.at(page.box.x + page.box.width / 2)); else page.gone()
    }
    function park() {
        NotesService.flushPad()
        sheet.park()
        if (!book.finding && page.typed.trim() !== "") Ui.noteDraft = page.typed
    }
    function _openAsked() {                      // the launcher asked for one item
        const id = Ui.noteOpenId
        if (id === "") return false
        Ui.noteOpenId = ""
        if (!book.item(id) || !sheet.open(id)) return false
        page.openId = id
        sheet.focusPage()
        return true
    }
    function fillWide() {                        // wide, with no note: the first one
        if (page.openId !== "") return
        const n = NotesService.items.find(x => x.kind === "note")
        if (n && sheet.open(n.id)) page.openId = n.id
    }

    // ── from the list to a note and back ──
    readonly property Item turning: page.wide ? sheetLayer : words
    readonly property rect turnBox: page.wide ? Qt.rect(sheetHost.x - 24, page.box.y, sheetHost.width + 48, page.box.height) : page.box
    function openNote(id) {
        if (id === page.openId) { sheet.focusPage(); return }
        if (!book.item(id) || !sheet.mayLeave()) return
        const w = pane.wordsOf(id), from = w && !page.wide ? Qt.point(w.x + 100, w.y + 12) : Qt.point(sheetHost.x + 120, sheetHost.y + 70)
        book.menuKey = ""
        turn.swap(page.turning, page.turnBox, from, false, () => { if (sheet.open(id)) { page.openId = id; sheet.focusPage() } })
    }
    function leaveNote() {
        if (!sheet.mayLeave()) return
        const id = page.openId
        turn.swap(words, page.box, Qt.point(sheetHost.x + 120, sheetHost.y + 70), false, () => { page.openId = ""; page.toRow(id) })
    }
    function toRow(id) { if (book.byKey[id]) pane.select(id); else pane.focusLine() }
    function dropNote() {
        const id = page.openId
        sheet.flush()
        turn.swap(page.turning, page.turnBox, Qt.point(sheetHost.x + 120, sheetHost.y + 200), false, () => {
            if (!book.drop(id)) { sheet.fault = book.fault; return }
            page.lost()
            pane.focusLine()
        })
    }
    function lost() {                            // the open note no longer exists
        if (page.openId === "" || sheet.item) return
        if (sheet.dirty) pane.setLine((pane.field.text + " " + N.draftText({ title: sheet.titleText, body: sheet.bodyText })).trim())
        const had = sheet.activeFocus
        sheet.clear()
        page.openId = ""
        if (page.wide) page.fillWide()
        if (had) pane.focusLine()
    }
    function resize() {
        if (!page.open || !page.begun || page.wide === page.wantWide) return
        if (!page.shown) { page.wide = page.wantWide; if (page.wide) page.fillWide(); return }
        const o = page.box, inNote = sheet.activeFocus
        const apply = () => {
            page.wide = page.wantWide
            if (page.wide) page.fillWide(); else if (sheet.mayLeave()) page.openId = ""
            if (page.openId !== "" && (inNote || !page.wide)) sheet.focusPage(); else pane.focusLine()
        }
        const s = page.screenRect                // the wide page covers the free area's middle, so both pictures lie in here
        const w = Math.min(1200, s.w - 24), x = Math.min(o.x, s.x + (s.w - w) / 2), r = Math.max(o.x + o.width, s.x + (s.w + w) / 2)
        turn.swap(stage, Qt.rect(x, Math.max(s.y, s.top), r - x, s.y + s.h - Math.max(s.y, s.top)), Qt.point(o.x + o.width / 2, o.y + o.height / 2), true, apply)
    }
    function back() {
        if (book.menuKey !== "") book.menuKey = ""
        else if (book.finding) pane.find(false)
        else if (page.openId !== "" && !page.wide) page.leaveNote()
        else if (page.wide && page.wasNarrow) page.askWide(false)
        else page.close()
    }
    function landed(id, from) {                  // a kept line runs down to its row
        if (!id) return
        pane.show(id)
        const w = pane.wordsOf(id)
        if (!w) return
        pane.awayKey = id
        fly.carry(from, Qt.point(w.x, w.y + (Math.min(w.h, from.h) - from.h) / 2), () => pane.awayKey = "")
    }

    onOpenChanged: if (page.open) page.begin(); else page.end()
    onWantWideChanged: page.resize()
    Component.onCompleted: if (page.open) page.begin()
    Component.onDestruction: if (page.begun) page.park()
    Connections { target: Ui; function onNoteOpenIdChanged() { if (page.begun && Ui.noteOpenId !== "") { const id = Ui.noteOpenId; Ui.noteOpenId = ""; page.openNote(id) } } }
    Connections { target: NotesService; function onItemsChanged() { if (page.begun) Qt.callLater(page.lost) } }
    onScreenRectChanged: page.reveal()
    Timer { interval: 60000; repeat: true; running: page.open; onTriggered: book.now = Date.now() }

    // the page's own keys; the text fields ask here first (Ctrl+E would only move their cursor) -> true when taken
    function key(e) {
        const ctrl = e.modifiers & Qt.ControlModifier, listed = page.openId === "" || page.wide
        if (e.key === Qt.Key_Escape) page.back()
        else if (ctrl && e.key === Qt.Key_E) page.askWide(!page.wantWide)
        else if (ctrl && e.key === Qt.Key_F) { if (listed) pane.find(true) }
        else if (ctrl && (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab)) { if (listed) { if (book.finding) pane.find(false); book.turnTab(e.key === Qt.Key_Tab ? 1 : -1); pane.changed() } }
        else return false
        return true
    }
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Notes")
    Keys.onPressed: e => { if (page.key(e) || ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_Z && book.undo())) e.accepted = true }

    NotesTrack {
        id: track
        screenRect: page.screenRect
        open: page.open
        lingering: turn.busy
        onReadyChanged: page.reveal()
        onTodayKeyChanged: { if (book.day === book.today) book.day = track.todayKey; book.today = track.todayKey }
    }
    NotesBook { id: book; win: track.tag }
    NotesPen { id: pen }

    Item { id: panel; x: page.box.x + 20; y: page.box.y + 20; width: Math.max(0, page.box.width - 40); height: Math.max(0, page.box.height - 40) }     // what takes the pointer
    Item {
        anchors.fill: parent
        opacity: page.shown ? 1 : 0
        Item {
            id: stage
            anchors.fill: parent
            NotesSmoke { id: smoke; edge: page.pad; x: page.box.x; y: page.box.y; width: page.box.width; height: page.box.height }
            MouseArea { anchors.fill: smoke; acceptedButtons: Qt.AllButtons; Accessible.ignored: true; onClicked: book.menuKey = "" }
            Item {
                id: words
                anchors.fill: parent
                NotesListPane {
                    id: pane
                    x: page.box.x + page.pad; y: page.box.y + page.pad
                    width: page.wide && page.roomy ? 400 : page.box.width - 2 * page.pad
                    height: page.box.height - 2 * page.pad
                    visible: page.wide && page.roomy || page.openId === ""
                    focus: true
                    book: book
                    ink: smoke.ink
                    keyFilter: page.key
                    wide: page.wide
                    openId: page.openId
                    field.onTextChanged: page.typed = pane.field.text
                    onCloseAsked: page.close()
                    onWideAsked: page.askWide(!page.wantWide)
                    onOpenAsked: id => page.openNote(id)
                    onWrote: (id, from) => page.landed(id, from)
                    onWent: (from, far) => fly.fall(from, far)
                }
                Item {
                    id: sheetLayer
                    anchors.fill: parent
                    Item {
                        id: sheetHost
                        readonly property bool beside: page.wide && page.roomy
                        x: page.box.x + page.pad + (beside ? 456 : 0); y: page.box.y + page.pad
                        width: page.box.width - 2 * page.pad - (beside ? 456 : 0)
                        height: page.box.height - 2 * page.pad
                        NotesSheet {
                            id: sheet
                            anchors.fill: parent
                            visible: page.openId !== ""
                            book: book
                            wide: sheetHost.beside
                            keyFilter: page.key
                            onLeaveAsked: page.leaveNote()
                            onCloseAsked: page.close()
                            onDropAsked: page.dropNote()
                        }
                    }
                }
            }
        }
    }
    NotesTurn { id: turn; anchors.fill: parent; onEnded: kind => { if (kind === "go" && !page.open) { page.shown = false; page.gone() } } }
    NotesFly { id: fly; anchors.fill: parent }
}
