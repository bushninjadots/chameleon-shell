pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

CustomizerCard {
    id: root
    title: qsTr("Context profile")
    badge: ContextProfile.current.toUpperCase()
    description: qsTr("Auto follows the focused app, DND, battery and playback. Pick a profile to keep it active. Off restores your usual settings.")
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        columnSpacing: 4
        rowSpacing: 4
        Repeater {
            model: ContextProfile.choices
            delegate: CustomizerChoice {
                required property string modelData
                text: modelData.toUpperCase()
                active: ContextProfile.selection === modelData
                hint: ContextProfile.hints[modelData]
                onPicked: ShellState.set("layout", "contextProfile", modelData)
            }
        }
    }
    CustomizerLabel {
        Layout.fillWidth: true
        text: ContextProfile.hints[ContextProfile.current]
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        wrapMode: Text.WordWrap
    }
}
