pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: row
    property string title: ""
    property string value: ""
    property string parentText: ""
    property bool overridden: false
    property var options: []
    property var resetFn: null
    Layout.fillWidth: true
    spacing: Theme.spaceXs

    RowLayout {
        Layout.fillWidth: true
        EditorLabel { text: row.title; color: Theme.textSecondary; Layout.preferredWidth: 88 }
        EditorLabel { text: row.value; color: row.overridden ? Theme.text : Theme.textSecondary; Layout.fillWidth: true; elide: Text.ElideRight }
        EditorLabel { text: row.parentText; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
        EditorChip {
            text: "↺"; hint: "Reset " + row.title.toLowerCase() + " to its parent value"
            enabled: row.overridden && row.resetFn !== null
            Layout.fillWidth: false; implicitWidth: 22
            onPicked: row.resetFn()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 3
        Repeater {
            model: row.options
            EditorChip {
                required property var modelData
                text: modelData.t
                active: modelData.t === row.value
                onPicked: modelData.apply()
            }
        }
    }
}
