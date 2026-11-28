pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// LiveBarEditor primitive (was an inline component)
ColumnLayout {
    id: row
    property string title: ""
    property string value: ""
    property string parentText: ""
    property bool overridden: false
    property var options: []        // [{ t, apply: fn }]
    property var resetFn: null
    Layout.fillWidth: true; spacing: 5
    RowLayout {
        Layout.fillWidth: true
        EditorLabel { text: row.title; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 88 }
        EditorLabel { text: row.value; font.pixelSize: Theme.sizeSm; color: row.overridden ? Theme.text : Theme.textSecondary; Layout.fillWidth: true }
        EditorLabel { text: row.parentText; color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium }
        EditorLabel { text: "↺"; color: row.overridden ? Theme.signal : Theme.elevated; font.pixelSize: Theme.sizeLg + 1; Layout.leftMargin: 6
                MouseArea { anchors.fill: parent; anchors.margins: -6; enabled: row.overridden; cursorShape: Qt.PointingHandCursor; onClicked: row.resetFn() } }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: row.options
            Rectangle {
                id: opt
                required property var modelData
                Layout.fillWidth: true; implicitHeight: 17
                readonly property bool on: opt.modelData.t === row.value
                color: on ? Theme.signal : (om.containsMouse ? Theme.elevated : Theme.base)
                border.width: on ? 0 : 1; border.color: Theme.hairline
                EditorLabel { anchors.centerIn: parent; text: opt.modelData.t.toUpperCase(); color: opt.on ? Theme.base : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: opt.modelData.apply() }
            }
        }
    }
    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline; opacity: 0.6 }
}
