import QtQuick
import QtQuick.Layouts
import qs.services

// FirstRunTips — three things a new user needs to know about SYS.CFG; dismissed once and remembered.
Rectangle {
    radius: Theme.corner(8)
    id: root
    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + 16
    readonly property bool layers: ShellState.layout.settingsLook !== "window"
    property bool onHome: true   // the tips sit on HOME only: on every page they pushed the settings off the panel
    visible: onHome && !Ui.settingsTipsSeen
    color: Theme.surface
    border.width: 1
    border.color: Theme.outline

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 8
        spacing: 3

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            CustomizerLabel { text: "Start here"; color: Theme.text; font.pixelSize: Theme.sizeText; Layout.fillWidth: true }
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
            text: root.layers ? qsTr("Type anywhere to search every setting, or press Common settings for the ones people look for. All layers, or Esc, takes you back to the desktop in pieces.") : qsTr("CTRL+K searches every setting and jumps straight to the row.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: root.layers ? qsTr("Every change lands on the thread below: pull its ring back to undo. Advanced shows the finer settings.") : qsTr("Each tab has sections: in the sidebar when the panel is wide, as chips under the tab when it is narrow. ADVANCED shows the finer settings. Drag the title to move the panel; double-click it to put it back.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Choose a look first, then a context profile. Off changes nothing, Auto follows what you do, Battery saves power. Your clock, wallpaper, control center and privacy choices stay when you switch looks.")
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap
            text: qsTr("Risky changes get a 10 second undo. Undo & Reset, under %1, resets one part at a time.").arg(root.layers ? qsTr("System") : qsTr("System"))
            color: Theme.textSecondary; font.pixelSize: Theme.sizeText
        }
    }
}
