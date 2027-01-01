import QtQuick
import qs.services

// Kbd — a key, or a few pressed together, drawn as a small key cap. As tall as a line of reading text allows, and never
// narrower than it is tall, so a single letter gets a square key.
Rectangle {
    id: cap

    property alias text: legend.text
    property alias foregroundColor: legend.color
    property int pixelSize: Theme.sizeRead
    property bool bare: false               // only the letters, no cap: for text that lies straight on the wallpaper

    implicitHeight: Math.round(1.75 * Theme.sizeRead)
    implicitWidth: cap.bare ? legend.implicitWidth : Math.max(implicitHeight, legend.implicitWidth + 8)
    radius: Theme.corner(2)
    color: Qt.alpha(Theme.text, cap.bare ? 0 : 0.06)
    border { width: cap.bare ? 0 : 1; color: Theme.outline }

    Accessible.role: Accessible.StaticText
    Accessible.name: text

    Text {
        id: legend
        anchors.centerIn: parent
        color: Theme.textSecondary
        textFormat: Text.PlainText
        font { family: Theme.fontMono; pixelSize: cap.pixelSize; features: Theme.fontFeatures }
    }
}
