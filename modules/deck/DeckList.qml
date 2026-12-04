pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// DeckList — grouped rows. 4px dot: nominal = installed, muted = missing (keys have none). Selected row:
// 12% signal tint + 1px signal outline. Section headers are the groups the ruler indexes.
ListView {
    id: list
    required property var deckWin
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: list.deckWin.rows
    currentIndex: list.deckWin.sel
    highlightFollowsCurrentItem: false
    onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
    reuseItems: true

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.4; color: Theme.text
    }

    section.property: "sect"
    section.criteria: ViewSection.FullString
    section.delegate: Item {
        id: hdr
        required property string section
        width: list.width; height: 22
        Mono { y: 8; x: 4; text: hdr.section; color: Theme.muted; font.pixelSize: Theme.sizeXs }
    }

    delegate: Item {
        id: row
        required property var modelData
        required property int index
        readonly property var it: modelData.item
        readonly property bool on: index === list.deckWin.sel
        readonly property string sect: modelData.sect
        width: list.width; height: 24

        Rectangle {
            anchors.fill: parent; anchors.bottomMargin: 2
            visible: row.on || hover.hovered
            color: row.on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12) : (hover.hovered ? Theme.surface : "transparent")
            border.width: row.on ? 1 : 0; border.color: Theme.signal
            Behavior on color { ColorAnimation { duration: Theme.animMs(80) } }
        }
        Rectangle {
            visible: row.it.kind !== "key"
            x: 8; y: 9; width: 4; height: 4
            color: row.it.installed ? Theme.nominal : Theme.muted
        }
        Mono {
            x: 20; y: 4; width: Math.max(0, parent.width - x - tag.width - 14)
            text: row.it.name
            elide: Text.ElideRight
            color: row.it.installed ? (row.on ? Theme.text : Theme.textSecondary) : Theme.muted
            font.weight: row.on ? Font.Bold : Font.Medium
        }
        Mono {
            id: tag
            anchors.right: parent.right; anchors.rightMargin: 8; y: 6
            text: (DeckService.isPinned(row.it.id) ? "PIN " : "") + (row.it.kind === "key" ? row.it.keys[0] : row.it.tui ? "TUI" : row.it.kind.toUpperCase())
            width: Math.min(implicitWidth, Math.floor(parent.width * 0.42))
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            color: row.it.kind === "key" ? Theme.textSecondary : Theme.muted
            font.pixelSize: Theme.sizeXs
        }
        HoverHandler { id: hover }
        Accessible.role: Accessible.ListItem
        Accessible.name: row.it.kind === "key" ? qsTr("%1, %2").arg(row.it.name).arg(row.it.keys.join(", ")) : row.it.name
        Accessible.selected: row.on
        Accessible.onPressAction: list.deckWin.select(row.index)
        TapHandler {
            onTapped: list.deckWin.select(row.index)
            onDoubleTapped: { list.deckWin.select(row.index); if (row.it.kind !== "key") list.deckWin.runCurrent(false) }
        }
    }
}
