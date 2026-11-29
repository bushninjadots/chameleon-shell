pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.deck

// DeckBlade — the 260px spine: vernier ruler on the outer edge, UPD cartridge, tab strip + prompt, grouped list,
// CAPTURE cartridge. Solid chassis (no desktop text ghosting through the header).
Item {
    id: blade
    required property var deckWin
    width: 260
    function focusSearch() { search.focusInput() }

    MouseArea { anchors.fill: parent }        // swallow clicks so the scrim does not close the deck
    Rectangle { anchors.fill: parent; color: Theme.base }
    Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: Theme.hairline }

    DeckRuler {
        id: ruler
        x: 0; y: 6
        height: parent.height - 12
        deckWin: blade.deckWin
    }

    DeckUpdCap {
        id: upd
        x: 14; y: 10
        width: parent.width - 26
    }

    DeckSearch {
        id: search
        deckWin: blade.deckWin
        x: 14; y: upd.y + upd.height + 14
        width: parent.width - 26
    }

    DeckList {
        id: list
        deckWin: blade.deckWin
        x: 14; y: search.y + search.height + 8
        width: parent.width - 26
        height: cap.y - y - 10
    }

    DeckCaptureCap {
        id: cap
        x: 14; y: parent.height - height - 10
        width: parent.width - 26
    }
}
