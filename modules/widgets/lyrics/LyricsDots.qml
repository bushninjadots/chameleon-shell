pragma ComponentBehavior: Bound
import QtQuick

// LyricsDots — a stretch without words: three dots that fill up until the next line.
Row {
    id: dots
    required property var host
    required property real part
    property real size: 14
    spacing: size
    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("Music only")
    Repeater {
        model: 3
        Rectangle {
            required property int index
            width: dots.size; height: width; radius: width / 2
            color: dots.host.widgetInk.text
            border.width: dots.host.contour ? 1 : 0; border.color: dots.host.contourColor
            opacity: 0.3 + 0.7 * Math.max(0, Math.min(1, dots.part * 3 - index))
        }
    }
}
