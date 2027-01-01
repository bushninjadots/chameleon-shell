import QtQuick
import qs.services

// Tabular label for the Herdr drawer (JetBrains Mono, tnum). size: xs | sm | md.
Text {
    textFormat: Text.PlainText          // shows external text (titles, SSIDs, agent names): never parse markup
    property string size: "sm"
    property bool strong: true
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: size === "xs" ? Theme.sizeRead : size === "md" ? Theme.sizeMd : Theme.sizeRead
    font.weight: strong ? Font.Bold : Font.Medium
    font.letterSpacing: size === "xs" ? 0.6 : 0.3
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
