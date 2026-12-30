import QtQuick
import qs.services
import qs.components

// AutoRevertStrip — "Keep this change?", with the seconds left. Enter keeps, Escape goes back.
Rectangle {
    id: strip
    property int countdown: 0
    property string riskText: ""
    signal keep()
    signal revert()

    implicitWidth: 520; implicitHeight: 38
    radius: Theme.corner(8)
    Keys.onEscapePressed: strip.revert()
    Keys.onReturnPressed: strip.keep()
    Keys.onEnterPressed: strip.keep()
    color: Theme.base
    border.width: 1
    border.color: Theme.signal
    Column {
        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 1
        CustomizerLabel { text: qsTr("Keep this change? It goes back in %1 s").arg(strip.countdown); font.letterSpacing: 0; font.pixelSize: Theme.sizeRead }
        StatusMorph { text: strip.riskText; color: Theme.muted; font.pixelSize: Theme.sizeText; font.weight: Font.Medium; width: implicitWidth }   // R5: the change swaps in place
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; spacing: 6
        CustomizerChoice { width: 104; height: 24; text: qsTr("Keep changes"); active: true; onPicked: strip.keep() }
        CustomizerChoice { width: 60; height: 24; text: qsTr("Go back"); onPicked: strip.revert() }
    }
}