pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

CustomizerCard {
    id: root
    title: qsTr("Context and performance")
    badge: ContextProfile.current.toUpperCase()
    description: qsTr("Auto follows your activity. Gaming and Battery reduce optional effects. Focus and Presentation also reduce background polling. Off restores your usual settings. These profiles change runtime behavior, not your saved appearance.")
    GridLayout {
        Layout.fillWidth: true
        columns: width < 280 ? 2 : 4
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
        text: (ContextProfile.hints[ContextProfile.current] || ContextProfile.hints[ContextProfile.selection] || "") + "\n" + qsTr("Background polling interval: %1× normal").arg(ContextProfile.pollScale)
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        wrapMode: Text.WordWrap
    }
}
