pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

CustomizerCard {
    id: root
    title: qsTr("Context and performance")
    badge: ContextProfile.current.toUpperCase()
    description: qsTr("Full preserves normal refresh rates. Balanced reduces background polling. Zen reduces optional effects and polling. Auto follows your activity; Off restores your usual settings.")
    GridLayout {
        Layout.fillWidth: true
        columns: 3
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
        text: (ContextProfile.hints[ContextProfile.current] || "") + "\n" + qsTr("Background polling interval: %1× normal").arg(ContextProfile.pollScale)
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        wrapMode: Text.WordWrap
    }
}
