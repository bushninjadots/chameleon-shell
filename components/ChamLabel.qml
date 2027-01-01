import QtQuick
import qs.services

// ChamLabel — the shell's one label primitive (audit O-UX-1): Theme font + features, sizeRead bold, 0.5 tracking, plain
// text (labels show outside text: titles, SSIDs, names). The folder labels (BentoLabel, ConnLabel, …) are thin
// wrappers over it that keep their own tracking, so a change here reaches every panel.
Text {
    textFormat: Text.PlainText
    color: Theme.text
    font.family: Theme.font
    font.features: Theme.fontFeatures
    font.pixelSize: Theme.sizeRead
    font.weight: Font.Bold
    font.letterSpacing: 0.5
}
