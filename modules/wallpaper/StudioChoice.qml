pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// StudioChoice — a named setting with every option on show and the chosen one marked; options: [{ k, t, hint }].
ColumnLayout {
    id: root
    property string label: ""
    property var options: []
    property var current
    property bool enabledChoice: true
    signal picked(var key)
    Layout.fillWidth: true
    spacing: 4
    Text { visible: text !== ""; text: root.label; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold }
    Flow {
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: root.options
            StudioBtn {
                required property var modelData
                text: modelData.t; hint: modelData.hint || ""
                active: root.current === modelData.k
                enabledBtn: root.enabledChoice
                Accessible.role: Accessible.RadioButton
                Accessible.checked: active
                onClicked: root.picked(modelData.k)
            }
        }
    }
}
