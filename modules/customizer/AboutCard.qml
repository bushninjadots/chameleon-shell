pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// AboutCard — SYSTEM › ABOUT: shortcuts, panel position and the first-run tips.
CustomizerCard {
    required property var ctx
    title: "About SYS.CFG"
    badge: "CHAMELEON"
    description: "Every change applies live. Risky ones get a 10 second undo."
    Repeater {
        model: [ qsTr("CTRL+K  search every setting and jump to it"), qsTr("ESC  close the panel"),
                 qsTr("CHIPS  switch sections; LEFT / RIGHT move between them"), qsTr("ADVANCED  expand extra options in place"),
                 qsTr("LONG PRESS  a Home quick switch opens its full control"), qsTr(":: HEADER  drag to move; double-click resets position") ]
        CustomizerLabel { required property string modelData; Layout.fillWidth: true; text: modelData; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; wrapMode: Text.Wrap }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 6
        CustomizerChoice { text: "RESET PANEL POSITION"; hint: "Reset the settings panel position and size"; onPicked: ctx.resetPanelPos() }
        CustomizerChoice { text: "SHOW FIRST-RUN TIPS"; hint: "Show the tips card at the top again"; enabled: Ui.settingsTipsSeen; onPicked: Ui.settingsTipsSeen = false }
    }
}
