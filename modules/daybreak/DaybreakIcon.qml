import QtQuick
import QtQuick.Shapes
import qs.services

// DaybreakIcon — the Daybreak / Faultline glyphs (sandbox icons search, layers, image, bell, wifi, wave, x, check, the gamepad and the radio) as
// stroked GPU paths on LineIcon's 14x14 grid, so they read as one family with the rest of the shell.
Shape {
    id: icon
    property string name: "bell"
    property color color: Theme.text
    readonly property var paths: ({
        search: "M 6 1 C 9 1 11 3 11 6 C 11 9 9 11 6 11 C 3 11 1 9 1 6 C 1 3 3 1 6 1 Z M 9.5 9.5 L 13 13",
        layers: "M 7 1.5 L 12.5 4.5 L 7 7.5 L 1.5 4.5 Z M 1.5 7.4 L 7 10.4 L 12.5 7.4 M 1.5 10.1 L 7 13.1 L 12.5 10.1",
        image: "M 1.5 2.5 L 12.5 2.5 L 12.5 11.5 L 1.5 11.5 Z M 1.5 9.6 L 5 6.4 L 8 9 L 10 7.4 L 12.5 9.6 M 9.4 4.9 L 9.6 4.9",
        bell: "M 3.2 6.2 C 3.2 3.8 4.8 2 7 2 C 9.2 2 10.8 3.8 10.8 6.2 C 10.8 8.8 11.8 9.8 12.5 10.4 L 1.5 10.4 C 2.2 9.8 3.2 8.8 3.2 6.2 Z M 5.6 12.2 C 6.2 13 7.8 13 8.4 12.2",
        wifi: "M 1 5.5 C 4.5 2.5 9.5 2.5 13 5.5 M 3.5 8.5 C 5.5 6.8 8.5 6.8 10.5 8.5 M 6.4 11.5 L 7.6 11.5",
        wave: "M 1.5 6 L 1.5 8 M 4 4 L 4 10 M 6.5 2.5 L 6.5 11.5 M 9 4 L 9 10 M 11.5 6 L 11.5 8",
        close: "M 3 3 L 11 11 M 11 3 L 3 11",
        gamepad: "M 4 4 L 10 4 C 12.2 4 13 6.2 13 9 C 13 11.2 10.9 11.2 9.7 9.4 L 4.3 9.4 C 3.1 11.2 1 11.2 1 9 C 1 6.2 1.8 4 4 4 Z M 4.6 5.6 L 4.6 7.8 M 3.5 6.7 L 5.7 6.7 M 9 6.2 L 9 6.2 M 10.2 7.4 L 10.2 7.4",
        radio: "M 7 6.6 L 4.4 12.5 M 7 6.6 L 9.6 12.5 M 5.3 10.4 L 8.7 10.4 M 7 5.2 L 7 5.2 M 4.8 7.2 C 3.7 6 3.7 4.2 4.8 3 M 9.2 7.2 C 10.3 6 10.3 4.2 9.2 3 M 2.9 8.6 C 1 6.6 1 3.6 2.9 1.6 M 11.1 8.6 C 13 6.6 13 3.6 11.1 1.6",
        check: "M 2.5 7.4 L 5.6 10.4 L 11.5 3.8"
    })
    property real size: 16
    width: icon.size
    height: icon.size
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true
    ShapePath {
        strokeColor: icon.color
        strokeWidth: 1.3
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        scale: Qt.size(icon.size / 14, icon.size / 14)
        PathSvg { path: icon.paths[icon.name] || "" }
    }
}
