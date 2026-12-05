import QtQuick
import QtQuick.Layouts
import qs.services

// FirstRunTips — three things a new user needs to know about SYS.CFG; dismissed once and remembered.
Rectangle {
    id: root
    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 14
    visible: !Ui.settingsTipsSeen
    color: Theme.surface
    border.width: 1
    border.color: Theme.hairline

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 7
        spacing: 3

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            CustomizerLabel { text: "FIRST RUN // THREE THINGS"; color: Theme.signal; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
            CustomizerLabel {
                text: "✕"
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeRead
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Dismiss tips")
                    onClicked: Ui.settingsTipsSeen = true
                }
            }
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("CTRL+K searches every setting and jumps straight to the row.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Chips under each tab switch sections. ADVANCED expands extra options in place. Drag the :: header to move; RESET POSITION puts it back.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Risky changes get a 10 second undo. THEME / SHAPE / LAYOUT reset one domain.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
    }
}
