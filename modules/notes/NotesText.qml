import QtQuick
import qs.services

// NotesText — the words of the notes: thin and large for a heading, plain for a line, small and dimmer beside it.
Text {
    id: t
    property string role: "main"                 // head | main | sub
    readonly property int main: Math.round(Theme.sizeLg * 1.25)
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: t.role === "sub" ? Theme.textSecondary : Theme.text
    font.family: t.role === "head" ? Theme.fontDisplay : Theme.font
    font.pixelSize: t.role === "head" ? Math.round(Theme.sizeXl * 1.7) : t.role === "sub" ? Math.round(Theme.sizeLg * 1.08) : t.main
    font.weight: t.role === "head" ? Font.ExtraLight : Font.Light
}
