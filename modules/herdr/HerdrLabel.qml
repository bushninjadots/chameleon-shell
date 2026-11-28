import QtQuick
import qs.services

// Tabular label for the Herdr drawer (JetBrains Mono, tnum). size: xs | sm | md.
Text {
    property string size: "sm"
    property bool strong: true
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: size === "xs" ? Theme.sizeXs : size === "md" ? Theme.sizeMd : Theme.sizeSm
    font.weight: strong ? Font.Bold : Font.Medium
    font.letterSpacing: size === "xs" ? 0.6 : 0.3
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
