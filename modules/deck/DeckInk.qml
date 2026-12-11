pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.overview.canvas

// DeckInk — the deck's living ink: the overview's compact Inkform engine (CanvasSearchInk), fed from the deck. The orb
// sits in the header's slot left of the prompt and re-forms into the selected item (its program icon, else its first
// letter; the tab's letter when nothing is selected); typed letters burst into ink strokes on the prompt; a tendril
// runs from the orb down the list's gutter to the selected row. CanvasSearchInk stops its frame clock under reduced
// motion and the deck is Loader-gated, so nothing runs while the deck is closed.
Item {
    id: ink
    required property var deckWin
    required property DeckHeader header
    required property DeckList list
    readonly property bool inkActive: visible && width > 0      // CanvasSearchInk's host contract

    // one object per selection, so the orb re-forms only when the selection really changes
    readonly property var match: {
        const it = ink.deckWin.current
        if (!it) return { primary: ink.deckWin.query ? "?" : Ui.deckTab }      // no match: a question mark, not a tab letter
        return it.kind === "key" ? { primary: it.name } : { primary: it.name, cls: it.bin || "" }
    }

    CanvasSearchInk {
        anchors.fill: parent
        host: ink
        query: ink.deckWin.query
        editCursor: ink.header.cursorPosition
        activeMatch: ink.match
        orbCx: ink.header.x + 30
        orbCy: ink.header.y + ink.header.promptY + ink.header.promptH / 2
        orbR: 22
        wordX: ink.header.x + ink.header.inputX
        wordY: ink.header.y + ink.header.promptY + (ink.header.promptH - 42) / 2
        wordH: 42
        wordFontSize: ink.header.promptSize
        tendrilFade: true
        noMatch: ink.deckWin.rows.length === 0 && ink.deckWin.query !== ""
        rowStartX: ink.list.x + 30
        selectedRowY: ink.list.selY < 0 ? -1 : ink.list.y + ink.list.selY
    }
}
