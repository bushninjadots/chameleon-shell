pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckViewSwitch — LIST | KEYBOARD at the top of the KEYS tab: the same keybinds as rows or on a drawn keyboard
// (DeckKeyMap). Alt+K does the same; the prompt keeps the keyboard focus.
Rectangle {
    id: view
    required property var deckWin
    signal picked()
    width: row.width + 6; height: 34; radius: Theme.corner(8)
    color: Theme.surface; border.width: 1; border.color: Theme.outline

    Row {
        id: row
        x: 3; anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Repeater {
            model: [{ map: false, label: qsTr("List") }, { map: true, label: qsTr("Keyboard"), keys: "Alt+K" }]
            Rectangle {
                id: seg
                required property var modelData
                readonly property bool on: view.deckWin.keyMap === modelData.map
                width: segT.width + 24; height: 28; radius: Theme.corner(6)
                color: on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : hit.containsMouse ? Theme.elevated : "transparent"
                border.width: on ? 1 : 0; border.color: Theme.signal
                Row {
                    id: segT
                    anchors.centerIn: parent
                    spacing: 8
                    ChamLabel { text: seg.modelData.label; color: seg.on || hit.containsMouse ? Theme.text : Theme.textSecondary }
                    ChamLabel {
                        visible: seg.modelData.keys !== undefined
                        anchors.verticalCenter: parent.verticalCenter
                        text: seg.modelData.keys || ""; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
                    }
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: seg.modelData.map ? qsTr("Show the keybinds on a keyboard (Alt+K)") : qsTr("Show the keybinds as a list")
                    Accessible.checked: seg.on
                    Accessible.onPressAction: hit.clicked(null)
                    onClicked: { view.deckWin.keyMap = seg.modelData.map; view.picked() }
                }
            }
        }
    }
}
