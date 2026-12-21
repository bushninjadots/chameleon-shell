pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

ColumnLayout {
    id: root
    required property string barId
    required property bool frameless
    property bool single: false
    readonly property bool joined: ShellState.barInFrame(barId)
    Layout.fillWidth: true
    spacing: 4

    CustomizerLabel {
        visible: root.frameless || root.joined
        text: root.frameless ? qsTr("Frameless supplies no background or outline. Module backgrounds and outlines are hidden in this mode.")
              : qsTr("The screen frame supplies the surface for attached bar sections.")
        color: Theme.textSecondary
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    CustomizerChoice {
        visible: root.joined && !root.frameless
        text: qsTr("Open screen frame settings")
        onPicked: Ui.settingsTab = "windows/frames"
    }
    CustomizerLabel {
        visible: !root.frameless && !root.joined
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        text: qsTr("Bar fill, outline and corner radius are set in Module style below.")
    }

    IslandBackgrounds { barId: root.barId; frameless: root.frameless; single: root.single }
}
