pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// AboutCard — SYSTEM › ABOUT: shortcuts, what to do when the shell is stuck (tools/rescue.sh), panel position and the first-run tips.
CustomizerCard {
    required property var ctx
    title: "About settings"
    badge: "Chameleon"
    searchWords: "rescue stuck frozen crash restart unlock safe mode help"
    description: "Every change applies live. Risky ones get a 10 second undo."
    readonly property bool apart: ((ShellState.layout || {}).settingsLook || "apart") === "apart"
    CustomizerPicker {
        showLabel: true
        label: qsTr("Settings opens as")
        settingFile: "layout"; settingPath: "settingsLook"
        options: [ { v: "apart", t: qsTr("Layers"), hint: qsTr("Your desktop comes apart. Pick a layer, or type") }, { v: "window", t: qsTr("A window"), hint: qsTr("One window with all pages in a list") } ]
        current: apart ? "apart" : "window"
        onChose: v => ShellState.set("layout", "settingsLook", v)
    }
    Repeater {
        model: apart ? [ qsTr("Type  search every setting and jump to it"), qsTr("ESC  one step back, then close"), qsTr("Up / Down  move between the layers, Enter opens one"), qsTr("Alt+1 to 7  open a layer, 1 is the front one"),
                 qsTr("Ctrl+Z  undo the last change, Ctrl+Shift+Z have it again"), qsTr("Advanced  shows the finer settings on every page") ]
             : [ qsTr("CTRL+K  search every setting and jump to it"), qsTr("ESC  close the panel"),
                 qsTr("SECTIONS  listed under each page; LEFT / RIGHT move between them in a narrow panel"), qsTr("Advanced  shows the finer settings on every page"),
                 qsTr("Long press  a Home quick switch opens its full control"), qsTr("TITLE  drag it to move the panel; double-click puts it back") ]
        CustomizerLabel { required property string modelData; Layout.fillWidth: true; text: modelData; color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeText; wrapMode: Text.Wrap }
    }
    CustomizerNote {
        text: qsTr("If the shell or the lock screen ever gets stuck: press Ctrl+Alt+F3, log in, and run the command below with restart, safe or unlock after it. Ctrl+Alt+F1 or F2 brings you back.")
    }
    CustomizerLabel { Layout.fillWidth: true; text: "~/.config/quickshell/chameleon/tools/rescue.sh"; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeText; wrapMode: Text.WrapAnywhere }
    RowLayout {
        Layout.fillWidth: true; spacing: 6
        CustomizerChoice { text: "Reset panel position"; hint: "Reset the settings panel position and size"; onPicked: ctx.resetPanelPos() }
        CustomizerChoice { text: "Show first-run tips"; hint: "Show the tips card at the top again"; enabled: Ui.settingsTipsSeen; onPicked: Ui.settingsTipsSeen = false }
    }
}
