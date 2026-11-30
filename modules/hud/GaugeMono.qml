import QtQuick
import qs.services

// lifted from OpticalGaugeWidget.qml (was inline component Mono)
Text {
    textFormat: Text.PlainText          // shows external text (titles, SSIDs, agent names): never parse markup
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeXs
    font.weight: Font.Bold
    font.letterSpacing: 0.4
}
