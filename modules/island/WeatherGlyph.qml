import QtQuick
import qs.components

// WeatherGlyph — a LineIcon in a fixed-size box, so a layout never drives the icon's own width
// (LineIcon's path scale binds to its width; letting a Layout size it directly loops).
Item {
    id: glyph
    property alias name: icon.name
    property alias color: icon.color
    property real size: 14
    implicitWidth: glyph.size
    implicitHeight: glyph.size
    LineIcon { id: icon; width: glyph.size; height: glyph.size }
}
