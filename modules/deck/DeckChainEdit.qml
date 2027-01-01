pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components
import "../../services/deck/DeckAuto.js" as Auto

// DeckChainEdit — the chain being made (DeckChains.draft), under the inspector while the list stays usable: pick a row and
// "Add to chain", or type a command here, and say whether it should also start by itself. Enter goes from the name to the command, adds it, and on an empty one saves.
Item {
    id: pane
    required property var deckWin
    readonly property var draft: DeckChains.draft || ({ id: "", name: "", steps: [] })
    property string trouble: ""
    signal focusBack()

    function focusName() { nameIn.forceActiveFocus(); nameIn.selectAll() }
    // when it starts: "" only when you say, "login", "time" (the field beside it says which)
    property string when: ""
    function setWhen(to) {
        when = to
        DeckChains.change({ auto: to === "time" ? Auto.clock(timeIn.text) : to })
        if (to === "time") timeIn.forceActiveFocus()
    }
    function save() { if (when === "time" && !Auto.clock(timeIn.text)) { trouble = qsTr("Write a time, like 08:30."); timeIn.forceActiveFocus(); return } trouble = DeckChains.save(); if (!trouble) focusBack(); else if (!draft.name.trim()) focusName() }
    onDraftChanged: { trouble = ""; if (nameIn.text !== draft.name) nameIn.text = draft.name }
    Component.onCompleted: { start() }
    Connections { target: DeckChains; function onRoundChanged() { pane.start() } }
    function start() {
        nameIn.text = draft.name; when = draft.auto && draft.auto !== "login" ? "time" : draft.auto || ""; timeIn.text = when === "time" ? draft.auto : ""
        if (!draft.name && !draft.steps.length) focusName()
    }

    component Mono: ChamLabel { font.letterSpacing: 0.4 }
    component Field: Rectangle {
        id: field
        property alias input: line
        property string hint: ""
        height: 28; radius: Theme.corner(5); color: Theme.base
        border.width: 1; border.color: line.activeFocus ? Theme.signal : Theme.outline
        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; Accessible.ignored: true; onClicked: line.forceActiveFocus() }
        TextInput {
            id: line
            x: 8; width: parent.width - 16; anchors.verticalCenter: parent.verticalCenter; clip: true
            color: Theme.text; selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.3); selectedTextColor: Theme.text
            font.family: Theme.font; font.pixelSize: Theme.sizeRead
            Accessible.role: Accessible.EditableText; Accessible.name: field.hint
            Keys.onEscapePressed: pane.focusBack()
        }
        Mono { visible: !line.text; x: 8; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 16; elide: Text.ElideRight; text: field.hint; color: Theme.muted; font.pixelSize: Theme.sizeRead }
    }

    MouseArea { anchors.fill: parent }
    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: Theme.signal }
    Mono { id: head; x: 14; y: 10; text: pane.draft.id ? qsTr("Change a chain") : qsTr("New chain"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.2 }
    Field {
        id: nameField
        x: 14; y: 30; width: parent.width - 28; hint: qsTr("Its name, like “Update everything”")
        input.maximumLength: 48
        input.onTextEdited: DeckChains.change({ name: nameIn.text })
        input.onAccepted: stepIn.forceActiveFocus()
    }
    readonly property TextInput nameIn: nameField.input
    readonly property TextInput timeIn: timeField.input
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
            color: Theme.textSecondary; font.weight: Font.Medium; font.pixelSize: Theme.sizeRead
        }
        delegate: Item {
            id: step
            required property var modelData
            required property int index
            width: steps.width; height: 24
            Mono { anchors.verticalCenter: parent.verticalCenter; width: parent.width - tools.width - 8; elide: Text.ElideRight; text: (step.index + 1) + ".  " + step.modelData.name; font.pixelSize: Theme.sizeRead; color: Theme.text }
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
        x: 14; y: whenRow.y - height - 8; width: parent.width - 28; hint: qsTr("Type a command, Enter adds it")
        input.onAccepted: { if (stepIn.text.trim()) { DeckChains.addText(stepIn.text); stepIn.text = "" } else pane.save() }
    }
    Flow {
        id: whenRow
        x: 14; y: (warn.visible ? warn.y : buttons.y) - height - 8; width: parent.width - 28; spacing: 4
        DeckButton { text: qsTr("When I say"); label: qsTr("Only start it when I say"); on: pane.when === ""; onActivated: pane.setWhen(""); onEscaped: pane.focusBack() }
        DeckButton { text: qsTr("At login"); label: qsTr("Also start it when I log in"); on: pane.when === "login"; onActivated: pane.setWhen("login"); onEscaped: pane.focusBack() }
        DeckButton { text: qsTr("At a time"); label: qsTr("Also start it at a set time"); on: pane.when === "time"; onActivated: pane.setWhen("time"); onEscaped: pane.focusBack() }
        Field {
            id: timeField
            visible: pane.when === "time"; width: 64; hint: "08:30"; input.maximumLength: 5
            input.onTextEdited: DeckChains.change({ auto: Auto.clock(timeIn.text) })
            input.onAccepted: pane.save()
        }
        DeckButton { visible: pane.when === "time"; text: qsTr("Not at weekends"); on: pane.draft.work === true; onActivated: DeckChains.change({ work: !pane.draft.work }); onEscaped: pane.focusBack() }
    }
    Mono {
        id: warn
        visible: pane.when !== ""
        x: 14; y: buttons.y - implicitHeight - 8; width: parent.width - 28; wrapMode: Text.WordWrap
        text: qsTr("Then it runs in the background, so it can't ask for a password. A message says how it went."); color: Theme.textSecondary; font.weight: Font.Medium; font.pixelSize: Theme.sizeRead
    }
    Row {
        id: buttons
        x: 14; y: parent.height - height - 10; spacing: 4
        DeckButton { text: qsTr("Save"); primary: true; onActivated: pane.save(); onEscaped: pane.focusBack() }
        DeckButton { text: qsTr("Throw away"); onActivated: { DeckChains.draft = null; pane.focusBack() } onEscaped: pane.focusBack() }
        Mono { visible: pane.trouble !== ""; anchors.verticalCenter: parent.verticalCenter; leftPadding: 6; text: "[!] " + pane.trouble; color: Theme.warning; font.pixelSize: Theme.sizeRead }
    }
}
