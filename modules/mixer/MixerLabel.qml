pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// lifted from MixerDrawer.qml (was inline component Label)
Text {
    textFormat: Text.PlainText
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeSm
    font.weight: Font.Bold
    font.letterSpacing: 0.5
}
