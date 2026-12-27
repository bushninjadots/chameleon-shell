pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components

// DeckChainEdit — the chain being made (DeckChains.draft), under the inspector while the list stays usable: pick a row and
// "Add to chain", or type a command here. Enter goes from the name to the command, adds it, and on an empty one saves.
Item {
    id: pane
    required property var deckWin
    readonly property var draft: DeckChains.draft || ({ id: "", name: "", steps: [] })
    property string trouble: ""
    signal focusBack()

    function focusName() { nameIn.forceActiveFocus(); nameIn.selectAll() }
    function save() { trouble = DeckChains.save(); if (!trouble) focusBack(); else if (!draft.name.trim()) focusName() }
    onDraftChanged: { trouble = ""; if (nameIn.text !== draft.name) nameIn.text = draft.name }
    Component.onCompleted: { nameIn.text = draft.name; if (!draft.name && !draft.steps.length) focusName() }

    component Mono: ChamLabel { font.letterSpacing: 0.4 }
    component Field: Rectangle {
        id: field
        property alias input: line
        property string hint: ""
        height: 28; radius: Theme.corner(5); color: Theme.base
        border.width: 1; border.color: line.activeFocus ? Theme.signal : Theme.hairline
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: line.forceActiveFocus() }
        TextInput {
            id: line
            x: 8; width: parent.width - 16; anchors.verticalCenter: parent.verticalCenter; clip: true
            color: Theme.text; selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.3); selectedTextColor: Theme.text
            font.family: Theme.font; font.pixelSize: Theme.sizeSm
            Accessible.role: Accessible.EditableText; Accessible.name: field.hint
            Keys.onEscapePressed: pane.focusBack()
        }
        Mono { visible: !line.text; x: 8; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 16; elide: Text.ElideRight; text: field.hint; color: Theme.muted; font.pixelSize: Theme.sizeXs }
    }

    MouseArea { anchors.fill: parent }
    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: Theme.signal }
    Mono { id: head; x: 14; y: 10; text: pane.draft.id ? qsTr("CHANGE A CHAIN") : qsTr("NEW CHAIN"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.2 }
    Field {
        id: nameField
        x: 14; y: 30; width: parent.width - 28; hint: qsTr("Its name, like “Update everything”")
        input.maximumLength: 48
        input.onTextEdited: DeckChains.change({ name: nameIn.text })
        input.onAccepted: stepIn.forceActiveFocus()
    }
    readonly property TextInput nameIn: nameField.input
    readonly property TextInput stepIn: stepField.input

    ListView {
        id: steps
        x: 14; y: nameField.y + nameField.height + 6; width: parent.width - 28; height: Math.max(0, stepField.y - y - 6)
        clip: true; model: pane.draft.steps; boundsBehavior: Flickable.StopAtBounds; spacing: 2
        onCountChanged: positionViewAtEnd()
        Controls.ScrollBar.vertical: ChameleonScrollBar {}
        Mono {
            visible: steps.count === 0; width: parent.width; y: 6; wrapMode: Text.WordWrap
            text: qsTr("Pick commands in the list and press Add to chain (Alt+A), or type one below. They run in this order and stop if one fails.")
            color: Theme.textSecondary; font.weight: Font.Medium; font.pixelSize: Theme.sizeXs
        }
        delegate: Item {
            id: step
            required property var modelData
            required property int index
            width: steps.width; height: 24
            Mono { anchors.verticalCenter: parent.verticalCenter; width: parent.width - tools.width - 8; elide: Text.ElideRight; text: (step.index + 1) + ".  " + step.modelData.name; font.pixelSize: Theme.sizeXs; color: Theme.text }
            Row {
                id: tools
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Repeater {
                    model: [{ sign: "↑", say: qsTr("Move %1 up"), off: step.index === 0 }, { sign: "×", say: qsTr("Take %1 out"), off: false }]
                    Rectangle {
                        id: tool
                        required property var modelData
                        required property int index
                        width: 24; height: 22; radius: Theme.corner(4); opacity: modelData.off ? 0.35 : 1
                        color: act.containsMouse && !modelData.off ? Theme.elevated : "transparent"
                        Mono { anchors.centerIn: parent; text: tool.modelData.sign; color: Theme.textSecondary }
                        PanelAction {
                            id: act
                            anchors.fill: parent; hoverEnabled: true; enabled: !tool.modelData.off
                            label: tool.modelData.say.arg(step.modelData.name)
                            onActivated: tool.index === 0 ? DeckChains.lift(step.index) : DeckChains.drop(step.index)
                        }
                    }
                }
            }
        }
    }
    Field {
        id: stepField
        x: 14; y: buttons.y - height - 8; width: parent.width - 28; hint: qsTr("Type a command, Enter adds it")
        input.onAccepted: { if (stepIn.text.trim()) { DeckChains.addText(stepIn.text); stepIn.text = "" } else pane.save() }
    }
    Row {
        id: buttons
        x: 14; y: parent.height - height - 10; spacing: 4
        DeckButton { text: qsTr("Save"); primary: true; onActivated: pane.save(); onEscaped: pane.focusBack() }
        DeckButton { text: qsTr("Throw away"); onActivated: { DeckChains.draft = null; pane.focusBack() } onEscaped: pane.focusBack() }
        Mono { visible: pane.trouble !== ""; anchors.verticalCenter: parent.verticalCenter; leftPadding: 6; text: "[!] " + pane.trouble; color: Theme.warning; font.pixelSize: Theme.sizeXs }
    }
}
