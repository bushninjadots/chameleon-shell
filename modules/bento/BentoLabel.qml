import QtQuick
import qs.services

// BentoLabel — the panel's one text style (tabular JetBrains Mono, compact sizes).
Text {
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeSm
    font.weight: Font.Bold
    font.letterSpacing: 0.5
    elide: Text.ElideRight
}
