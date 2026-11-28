pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: pk
    property var options: []          // [{ v, t }]
    property var current
    signal chose(var v)

    Layout.fillWidth: true
    spacing: 3

    Repeater {
        model: pk.options
        CustomizerChoice {
            required property var modelData
            text: modelData.t
            hint: modelData.hint || ""
            active: pk.current === modelData.v
            onPicked: pk.chose(modelData.v)
        }
    }
}
