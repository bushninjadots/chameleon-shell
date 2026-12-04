import QtQuick
import qs.services

// HubText — the Control Hub's text default: UI face, primary ink, one line that elides.
Text {
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: Theme.sizeLg
    elide: Text.ElideRight
    textFormat: Text.PlainText
    Accessible.role: Accessible.StaticText
    Accessible.name: text
}
