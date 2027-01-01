import QtQuick
import QtQuick.Layouts
import qs.services

// StudioNote — a line of explanation; `bad` marks a problem.
Text {
    property bool bad: false
    visible: text !== ""
    Layout.fillWidth: true
    wrapMode: Text.Wrap
    textFormat: Text.PlainText
    color: bad ? Theme.warning : Theme.textSecondary
    font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeRead
}
