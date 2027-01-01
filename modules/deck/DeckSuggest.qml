pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckSuggest — choices for the <field> being filled (DeckService.suggest → tools/deck-suggest.py): paths, installed
// packages, presets, fixed values. ↑↓ in the field highlights one, Tab takes it, a click takes it too.
Column {
    id: sug
    required property var deckWin
    readonly property var list: DeckService.suggestions
    visible: sug.deckWin.fillIndex >= 0 && list.length > 0
    spacing: 1

    ChamLabel {
        text: qsTr("Suggestions · ↑↓ pick · Tab take")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1
        bottomPadding: 3
    }
    Repeater {
        model: sug.list
        Item {
            id: opt
            required property string modelData
            required property int index
            readonly property bool on: sug.deckWin.suggestIndex === index
            width: sug.width; height: 24
            Rectangle {
                anchors.fill: parent; radius: Theme.corner(4)
                visible: opt.on || optHover.hovered
                color: opt.on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14) : Theme.elevated
                border.width: opt.on ? 1 : 0; border.color: Theme.signal
            }
            ChamLabel {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 16; elide: Text.ElideMiddle
                text: opt.modelData
                color: Theme.nominal; font.weight: Font.Medium
            }
            HoverHandler { id: optHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { sug.deckWin.acceptSuggestion(opt.modelData); if (sug.deckWin.fillInput) sug.deckWin.fillInput.forceActiveFocus() } }
            Accessible.role: Accessible.ListItem
            Accessible.name: opt.modelData
            Accessible.selected: opt.on
        }
    }
}
