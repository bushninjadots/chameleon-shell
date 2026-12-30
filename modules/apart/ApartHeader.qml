import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer
import "ApartMath.js" as AM

// ApartHeader — over the words of a layer (in SettingsPanel): its name, the way back to all layers, and the desktop itself.
ColumnLayout {
    id: root
    required property var host
    property var stage: null
    readonly property var about: stage && stage.cur >= 0 ? AM.LAYERS[stage.cur] : ({ t: qsTr("Quick switches"), d: qsTr("The whole desktop: looks, and the things you change most.") })
    spacing: 4
    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        ApartWord { framed: true; text: qsTr("All layers"); hint: qsTr("Back to the whole stack (Esc)"); onPicked: { Ui.settingsQuery = ""; root.stage.peek = false; root.stage.mode = "one"; root.stage.back() } }
        Item { Layout.fillWidth: true }
        ApartWord { text: root.stage && root.stage.peek ? qsTr("Back to the layer") : qsTr("See the real desktop"); hint: root.stage && root.stage.peek ? qsTr("Brings the layers back") : qsTr("Hides the layers. What you change here shows on the desktop itself"); onPicked: root.stage.peek = !root.stage.peek }
        ApartWord { text: "✕"; hint: qsTr("Close Settings"); Accessible.name: qsTr("Close Settings"); onPicked: Ui.settingsOpen = false }
    }
    Text { Layout.fillWidth: true; Layout.topMargin: 4; text: root.about.t; color: Theme.text; elide: Text.ElideRight; font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl; weight: Font.DemiBold } }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.Wrap; text: root.about.d; color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
        CustomizerChoice { visible: root.host.changedCount > 0; text: qsTr("%1 CHANGED").arg(root.host.changedCount); hint: qsTr("Opens Undo & reset"); Layout.fillWidth: false; implicitWidth: captionWidth + 12; onPicked: root.host.jumpTo("system", "history") }
        CustomizerChoice { text: qsTr("ADVANCED"); hint: qsTr("Shows the finer settings"); active: Ui.settingsAdvanced; Layout.fillWidth: false; implicitWidth: captionWidth + 12; onPicked: Ui.settingsAdvanced = !Ui.settingsAdvanced }
    }
}
