import QtQuick
import qs.services

// KeyHints — the shared one-line key legend at the foot of an overlay (audit V-7): keycaps + a word each, Esc last.
// hints: [{ k: "←→", t: "choose" }, { k: "⏎", t: "run" }, { k: "Esc", t: "close" }]
Flow {
    id: hints
    property var hints: []
    spacing: 10
    Accessible.role: Accessible.StaticText
    Accessible.name: hints.hints.map(h => h.k + " " + h.t).join(", ")
    Repeater {
        model: hints.hints
        Row {
            required property var modelData
            spacing: Theme.spaceXs
            Kbd { text: modelData.k; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.t
                textFormat: Text.PlainText
                color: Theme.textSecondary
                font.family: Theme.font; font.features: Theme.fontFeatures
                font.pixelSize: Theme.sizeXs; font.letterSpacing: 0.5
            }
        }
    }
}
