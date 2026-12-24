pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// AboutCard — SYSTEM › ABOUT: shortcuts, panel position and the first-run tips.
CustomizerCard {
    required property var ctx
    title: "About settings"
    badge: "CHAMELEON"
    description: "Every change applies live. Risky ones get a 10 second undo."
    Repeater {
        model: [ qsTr("CTRL+K  search every setting and jump to it"), qsTr("ESC  close the panel"),
                 qsTr("SECTIONS  listed under each page; LEFT / RIGHT move between them in a narrow panel"), qsTr("ADVANCED  shows the finer settings on every page"),
                 qsTr("LONG PRESS  a Home quick switch opens its full control"), qsTr("TITLE  drag it to move the panel; double-click puts it back") ]
        CustomizerLabel { required property string modelData; Layout.fillWidth: true; text: modelData; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; wrapMode: Text.Wrap }
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 6
        CustomizerChoice { text: "RESET PANEL POSITION"; hint: "Reset the settings panel position and size"; onPicked: ctx.resetPanelPos() }
        CustomizerChoice { text: "SHOW FIRST-RUN TIPS"; hint: "Show the tips card at the top again"; enabled: Ui.settingsTipsSeen; onPicked: Ui.settingsTipsSeen = false }
    }
}
