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
    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        EditorLabel { text: row.title; color: Theme.textSecondary; Layout.preferredWidth: 100 }
        EditorLabel { text: row.value; color: row.overridden ? Theme.text : Theme.textSecondary; Layout.fillWidth: true; elide: Text.ElideRight }
        EditorLabel { text: row.parentText; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium }
        EditorChip {
            text: "↺"; hint: "Reset " + row.title.toLowerCase() + " to its parent value"
            enabled: row.overridden && row.resetFn !== null
            Layout.fillWidth: false; implicitWidth: 22
            onPicked: row.resetFn()
        }
    }

    Flow {   // every word whole: spare width is shared out, and a set that is too long wraps
        id: set
        Layout.fillWidth: true
        spacing: 3
        property real need: 0
        function measure() {
            let n = -spacing
            for (const c of children) if (c.captionWidth !== undefined) n += c.captionWidth + 14 + spacing
            need = n
        }
        readonly property real spare: need > 0 && need <= width ? Math.floor((width - need) / Math.max(1, row.options.length)) : 0
        Repeater {
            model: row.options
            onItemAdded: Qt.callLater(set.measure)
            onItemRemoved: Qt.callLater(set.measure)
            EditorChip {
                required property var modelData
                width: captionWidth + 14 + set.spare
                text: modelData.t
                active: modelData.t === row.value
                onPicked: modelData.apply()
            }
        }
    }
}
