pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckHints — the deck's footer: how to get around, as key caps with one or two words each. What a row can do (run,
// copy, pin…) is on the inspector's buttons, with its keys, so it is not repeated here. The keyboard picture has no
// other button, so its hint can be clicked.
Flow {
    id: hints
    required property var deckWin
    spacing: 18

    Repeater {
        model: {
            const w = hints.deckWin
            if (w.fillIndex >= 0) return [
                { keys: ["TAB"], label: qsTr("Next field") }, { keys: ["ENTER"], label: qsTr("Run") }, { keys: ["ESC"], label: qsTr("Back to the list") }]
            const list = [{ keys: ["↑", "↓"], label: qsTr("Move") }, { keys: ["PGUP", "PGDN"], label: qsTr("Jump a group") }]
            if (w.query) return list.concat([{ keys: ["ESC"], label: qsTr("Clear the search") }])
            list.push({ keys: ["TAB"], label: qsTr("Next tab") })
            if (Ui.deckTab === "KEYS") list.push({ keys: ["ALT", "K"], label: w.keyMap ? qsTr("Back to the list") : qsTr("Show on a keyboard"), fn: () => { w.keyMap = !w.keyMap } })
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
                        color: hit.containsMouse ? Theme.elevated : Theme.surface; border.width: 1; border.color: Theme.hairline
                        ChamLabel { id: capT; anchors.centerIn: parent; text: cap.modelData; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
                    }
                }
                ChamLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 4
                    text: hint.modelData.label
                    color: hit.containsMouse ? Theme.text : Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                }
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                enabled: hint.modelData.fn !== undefined
                hoverEnabled: enabled; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                Accessible.role: Accessible.Button; Accessible.ignored: !enabled; Accessible.name: hint.modelData.label
                Accessible.onPressAction: if (enabled) hint.modelData.fn()
                onClicked: hint.modelData.fn()
            }
        }
    }
}
