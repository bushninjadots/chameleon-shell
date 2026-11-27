import QtQuick
import qs.services

// Tabular monospace label used by every bar module.
Text {
    property bool strong: false
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeMd
    font.weight: strong ? Font.Bold : Font.Medium
    font.letterSpacing: 0.5
    verticalAlignment: Text.AlignVCenter
}
