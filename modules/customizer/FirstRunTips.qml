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
            CustomizerLabel { text: "FIRST RUN // START HERE"; color: Theme.signal; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
            CustomizerChoice {
                Layout.fillWidth: false
                implicitWidth: 22
                implicitHeight: 24
                text: "✕"
                hint: qsTr("Dismiss tips")
                onPicked: Ui.settingsTipsSeen = true
            }
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("CTRL+K searches every setting and jumps straight to the row.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Chips under each tab switch sections. ADVANCED expands extra options in place. Drag the :: header to move; RESET POS puts it back.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Start with your preferred look and the existing context profile. OFF preserves your ordinary settings; AUTO adapts; BATTERY reduces optional background work.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Risky changes get a 10 second undo. SYSTEM › RESET resets one domain at a time.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
    }
}
