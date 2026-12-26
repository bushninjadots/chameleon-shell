import QtQuick
import qs.services

// GamesLabel — a line of words in the Continue playing widget. On the wide picture they take the theme's own colours, the
// ones of the shade under them; elsewhere the widget's, outlined where the wallpaper is mixed.
Text {
    required property var host
    property bool strong: false
    textFormat: Text.PlainText
    elide: Text.ElideRight
    wrapMode: Text.Wrap
    color: host.words
    style: host.contour && !host.onPicture ? Text.Outline : Text.Normal
    styleColor: host.contourColor
    font { family: strong ? Theme.fontDisplay : Theme.font; weight: strong ? Font.ExtraBold : Font.Medium; features: Theme.fontFeatures }
}
