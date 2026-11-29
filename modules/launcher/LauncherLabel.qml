import QtQuick
import qs.services

// lifted from Launcher.qml (was inline component Label)
// Plain text always: labels show clipboard history and app names (untrusted). AutoText would render an entry
// containing HTML (an <img> tag logged "StyledText - Invalid base url"), and could restyle the launcher.
Text {
    textFormat: Text.PlainText
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeSm
    font.weight: Font.Bold
    font.letterSpacing: 0.4
}
