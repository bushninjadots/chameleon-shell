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
        text: root.frameless ? qsTr("FRAMELESS has no background or outline, and hides those of its modules too.")
              : qsTr("The screen frame supplies the surface for attached bar sections.")
        color: Theme.textSecondary
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    CustomizerChoice {
        visible: root.joined && !root.frameless
        text: qsTr("Open screen frame settings")
        onPicked: Ui.settingsTab = "bar/frame"
    }
    CustomizerLabel {
        visible: !root.frameless && !root.joined
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        text: qsTr("The fill, outline and corners of the bar itself are in Bar and island style above.")
    }

    IslandBackgrounds { barId: root.barId; frameless: root.frameless; single: root.single }
}
