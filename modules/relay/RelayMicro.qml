import QtQuick
import qs.services

// RelayMicro — the Overcast Relay micro label (sandbox .rl-micro / .hw-micro): mono, 8 px, wide tracking, uppercase.
Text {
    textFormat: Text.PlainText
    color: Theme.muted
    font.family: Theme.fontMono
    font.pixelSize: Theme.sizeXs
    font.weight: Font.Medium
    font.letterSpacing: 1.6
    font.capitalization: Font.AllUppercase
    font.features: Theme.fontFeatures
    elide: Text.ElideRight
}
