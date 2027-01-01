pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckHints — the deck's footer: how to get around, as key caps with one or two words each. What a row can do (run,
// copy, pin…) is on the inspector's buttons, with its keys, so it is not repeated here.
Flow {
    id: hints
    required property var deckWin
    spacing: 16

    Repeater {
        model: {
            const w = hints.deckWin
            if (w.rebinding) return [{ keys: ["ESC"], label: qsTr("Leave it as it is") }]
            if (w.assign && w.fillIndex < 0) return [{ keys: ["↑", "↓"], label: qsTr("Move") }, { keys: ["ENTER"], label: qsTr("Give it these keys") }, { keys: ["ESC"], label: qsTr("Never mind") }]
            if (w.fillIndex >= 0) return [
                { keys: ["TAB"], label: qsTr("Next field") }, { keys: ["ENTER"], label: qsTr("Run") }, { keys: ["ESC"], label: qsTr("Back to the list") }]
            const list = [{ keys: ["↑", "↓"], label: qsTr("Move") }, { keys: ["PGUP", "PGDN"], label: qsTr("Jump a group") }]
            if (w.query) return list.concat([{ keys: ["ESC"], label: qsTr("Clear the search") }])
            list.push({ keys: ["TAB"], label: qsTr("Next tab") })
            return list.concat([{ keys: ["ESC"], label: qsTr("Close") }])
        }
        Item {
            id: hint
            required property var modelData
            width: parts.width; height: 22
            Row {
                id: parts
                spacing: 4
                Repeater {
                    model: hint.modelData.keys
                    Rectangle {
                        id: cap
                        required property string modelData
                        width: Math.max(22, capT.implicitWidth + 10); height: 22; radius: Theme.corner(4)
                        color: Theme.surface; border.width: 1; border.color: Theme.outline
                        ChamLabel { id: capT; anchors.centerIn: parent; text: cap.modelData; font.pixelSize: Theme.sizeRead; color: Theme.textSecondary }
                    }
                }
                ChamLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 4
                    text: hint.modelData.label
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
                }
            }
        }
    }
}
