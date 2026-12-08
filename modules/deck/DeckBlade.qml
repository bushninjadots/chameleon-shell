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
    property bool updatesOpen: false
    property bool captureOpen: false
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

    DeckSearch {
        id: search
        deckWin: blade.deckWin
        x: 14; y: 10
        width: parent.width - 26
    }

    DeckList {
        id: list
        deckWin: blade.deckWin
        x: 14; y: search.y + search.height + 8
        width: parent.width - 26
        height: Math.max(0, utility.y - y - 8)
    }

    Text {
        x: list.x; y: list.y + 6; width: list.width
        visible: blade.deckWin.rows.length === 0
        wrapMode: Text.WordWrap
        text: blade.deckWin.query.length > 0
              ? qsTr("No matching keys, tools or commands · ESC clears the filter")
              : DeckService.scanning ? qsTr("Scanning the deck…") : qsTr("Nothing here yet")
        color: Theme.textSecondary
        font.family: Theme.font
        font.pixelSize: Theme.sizeSm
    }

    Column {
        id: utility
        x: 14; y: parent.height - height - 8
        width: parent.width - 26
        spacing: 4

        Repeater {
            model: [qsTr("Updates"), qsTr("Capture")]
            delegate: Item {
                id: disclosure
                required property string modelData
                required property int index
                readonly property bool open: index === 0 ? blade.updatesOpen : blade.captureOpen
                width: utility.width
                height: 24
                Rectangle { width: parent.width; height: 1; color: Theme.hairline }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (disclosure.open ? "▾ " : "▸ ") + disclosure.modelData
                    color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeSm
                }
                PanelAction {
                    anchors.fill: parent
                    label: (disclosure.open ? qsTr("Collapse %1") : qsTr("Expand %1")).arg(disclosure.modelData)
                    onActivated: {
                        if (disclosure.index === 0) blade.updatesOpen = !blade.updatesOpen
                        else blade.captureOpen = !blade.captureOpen
                    }
                }
            }
        }
        DeckUpdCap { width: parent.width; visible: blade.updatesOpen }
        DeckCaptureCap { width: parent.width; visible: blade.captureOpen }
    }
}
