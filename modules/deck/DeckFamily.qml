pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckFamily — the KEYS inspector's "ALSO IN <group>" list: other binds of the same group, same modifiers first,
// at most 8 then "+N more". Clicking one selects it in the list.
Column {
    id: famCol
    required property var leaf
    visible: famCol.leaf.isKey && famCol.leaf.siblings.length > 0
    width: parent.width; spacing: 2; topPadding: 12
    Mono {
        text: qsTr("Also in %1").arg(famCol.leaf.it ? String(famCol.leaf.it.group).replace(/^(KEYS \/\/|IN) /, "") : "")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.2
        bottomPadding: 4
    }
    Repeater {
        model: famCol.leaf.siblings
        Item {
            id: sib
            required property var modelData
            width: parent.width; height: 26
            Rectangle { anchors.fill: parent; radius: Theme.corner(5); visible: sibHover.hovered; color: Theme.elevated }
            Mono {
                x: 6; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - sibKeys.implicitWidth - 24; elide: Text.ElideRight
                text: sib.modelData.name; color: Theme.textSecondary; font.weight: Font.Medium
            }
            Mono {
                id: sibKeys
                anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
                text: String(sib.modelData.keys[0] || "").split("+").join(" + ")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
            HoverHandler { id: sibHover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                onTapped: {
                    const i = famCol.leaf.deckWin.rows.findIndex(r => r.item.id === sib.modelData.id)
                    if (i >= 0) famCol.leaf.deckWin.select(i)
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Select %1").arg(sib.modelData.name)
        }
    }
    Mono {
        visible: famCol.leaf.family.length > famCol.leaf.siblings.length
        text: qsTr("+%1 more in the list").arg(famCol.leaf.family.length - famCol.leaf.siblings.length)
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
        leftPadding: 6; topPadding: 4
    }
    component Mono: ChamLabel { font.letterSpacing: 0.4 }
}
