import QtQuick
import qs.services

// LyricsLabel — the small print of the lyrics widget: song, artist, notes. Outlined where the wallpaper under it is mixed.
Text {
    required property var host
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: host.widgetInk.text
    style: host.contour ? Text.Outline : Text.Normal
    styleColor: host.contourColor
    font { family: Theme.font; pixelSize: Theme.sizeLg; features: Theme.fontFeatures }
}
