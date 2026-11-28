pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: picker
    required property string mk
    required property string mode
    Layout.fillWidth: true
    EditorLabel { text: "MEDIA DISPLAY" }
    RowLayout {
        Layout.fillWidth: true
        Repeater {
            model: ["rotor", "wave", "ring", "deck"]
            EditorChip {
                required property string modelData
                text: modelData.toUpperCase()
                active: picker.mode === modelData
                onPicked: ShellState.setModule(picker.mk, "mediaLayout", modelData)
            }
        }
    }
}
