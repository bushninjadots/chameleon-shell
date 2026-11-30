pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// lifted from HudFramesLayer.qml (was inline component HudText)
Text {
    textFormat: Text.PlainText          // shows external text (titles, SSIDs, agent names): never parse markup
    color: Theme.hudMuted
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeXs
    font.weight: Font.Medium
    font.letterSpacing: 0.2
}
