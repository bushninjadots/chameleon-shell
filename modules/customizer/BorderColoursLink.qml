import QtQuick
import QtQuick.Layouts
import qs.services

// BorderColoursLink — on the cards about a border's shape: opens the card that holds all border colours.
CustomizerChoice {
    text: qsTr("BORDER COLOURS ›")
    hint: qsTr("Opens Borders & outlines, where every border colour is")
    Layout.fillWidth: false
    implicitWidth: captionWidth + 20
    onPicked: { Ui.settingsTab = "look/colours"; Ui.settingsJumpCard = "Borders & outlines" }
}
