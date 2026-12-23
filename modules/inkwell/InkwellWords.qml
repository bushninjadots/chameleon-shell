import QtQuick
import qs.services

// InkwellWords — a line of text on Inkwell's slim line.
Text {
    textFormat: Text.PlainText
    elide: Text.ElideRight
    width: parent.width
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: InkwellState.textMain
}
