import QtQuick
import qs.services
import qs.modules.bento

// IslandField — one-line text entry for the popups (note text, reminder time, timer minutes). Enter = accepted().
Rectangle {
    id: field
    property alias text: input.text
    property string placeholder: ""
    property bool hintStays: false       // the placeholder stays until you type, also with the cursor in the field
    property alias validator: input.validator
    property alias maximumLength: input.maximumLength
    readonly property bool acceptable: input.acceptableInput && input.text.length > 0
    signal accepted()
    function clear() { input.text = "" }
    function takeFocus() { input.forceActiveFocus() }
    implicitHeight: 24
    implicitWidth: 80
    radius: Theme.corner(6)
    color: Theme.base
    border.width: 1
    border.color: input.activeFocus ? Theme.signal : Theme.outline
    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 6; anchors.rightMargin: 6
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.text
        selectionColor: Theme.signal
        selectedTextColor: Theme.base
        font.family: Theme.font
        font.pixelSize: Theme.sizeRead
        clip: true
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.name: field.placeholder
        onAccepted: field.accepted()
        Keys.onEscapePressed: e => { if (input.text) { input.text = ""; e.accepted = true } else e.accepted = false }
    }
    BentoLabel {
        anchors.verticalCenter: parent.verticalCenter
        x: 6
        visible: !input.text && (field.hintStays || !input.activeFocus)
        text: field.placeholder
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        font.weight: Font.Medium
    }
}
