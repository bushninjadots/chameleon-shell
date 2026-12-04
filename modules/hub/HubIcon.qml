import QtQuick
import QtQuick.Shapes
import qs.services

// HubIcon — the Control Hub's glyphs on the same 14×14 / 1.25 px stroke grid as components/LineIcon, plus the shapes
// the sandbox hub needs that LineIcon lacks (bluetooth, moon, plane, cup, transport, layers, image…).
Shape {
    id: icon
    property string name: ""
    property color color: Theme.text
    readonly property var paths: ({
        wifi: "M 1 5.5 C 4.5 2.5 9.5 2.5 13 5.5 M 3.5 8.5 C 5.5 6.8 8.5 6.8 10.5 8.5 M 6.4 11.5 L 7.6 11.5",
        bt: "M 3.8 4.2 L 10 9.8 L 7 12.5 L 7 1.5 L 10 4.2 L 3.8 9.8",
        bellOff: "M 3.2 6.2 C 3.2 3.8 4.8 2 7 2 C 9.2 2 10.8 3.8 10.8 6.2 C 10.8 8.8 11.8 9.8 12.5 10.4 L 1.5 10.4 C 2.2 9.8 3.2 8.8 3.2 6.2 Z M 5.6 12.2 C 6.2 13 7.8 13 8.4 12.2 M 1.5 1.5 L 12.5 12.5",
        bell: "M 3.2 6.2 C 3.2 3.8 4.8 2 7 2 C 9.2 2 10.8 3.8 10.8 6.2 C 10.8 8.8 11.8 9.8 12.5 10.4 L 1.5 10.4 C 2.2 9.8 3.2 8.8 3.2 6.2 Z M 5.6 12.2 C 6.2 13 7.8 13 8.4 12.2",
        moon: "M 11.5 9.2 C 7.6 10.4 3.6 6.4 4.8 2.5 C 2.8 3.3 1.5 5.3 1.5 7.5 C 1.5 10.3 3.7 12.5 6.5 12.5 C 8.7 12.5 10.7 11.2 11.5 9.2 Z",
        plane: "M 7 1.5 C 7.7 1.5 8 2.4 8 3.4 L 8 5.6 L 12.5 8.2 L 12.5 9.4 L 8 8.1 L 8 10.6 L 9.4 11.8 L 9.4 12.7 L 7 12 L 4.6 12.7 L 4.6 11.8 L 6 10.6 L 6 8.1 L 1.5 9.4 L 1.5 8.2 L 6 5.6 L 6 3.4 C 6 2.4 6.3 1.5 7 1.5 Z",
        cup: "M 2 5 L 10 5 L 9.2 11.8 L 2.8 11.8 Z M 10 6.4 C 12.6 6.4 12.6 9.6 9.6 9.6 M 4.5 1.5 L 4.5 3 M 7 1.5 L 7 3",
        vol: "M 1.5 5.2 L 4.2 5.2 L 7.8 2.2 L 7.8 11.8 L 4.2 8.8 L 1.5 8.8 Z M 10.2 4.8 C 11.6 6 11.6 8 10.2 9.2 M 12 3.2 C 14 5.2 14 8.8 12 10.8",
        volMute: "M 1.5 5.2 L 4.2 5.2 L 7.8 2.2 L 7.8 11.8 L 4.2 8.8 L 1.5 8.8 Z M 10 5 L 13.5 9 M 13.5 5 L 10 9",
        sun: "M 7 4.5 C 8.4 4.5 9.5 5.6 9.5 7 C 9.5 8.4 8.4 9.5 7 9.5 C 5.6 9.5 4.5 8.4 4.5 7 C 4.5 5.6 5.6 4.5 7 4.5 Z M 7 1 L 7 2.3 M 7 11.7 L 7 13 M 1 7 L 2.3 7 M 11.7 7 L 13 7 M 2.8 2.8 L 3.7 3.7 M 10.3 10.3 L 11.2 11.2 M 2.8 11.2 L 3.7 10.3 M 10.3 3.7 L 11.2 2.8",
        grid: "M 1.5 1.5 L 5.5 1.5 L 5.5 5.5 L 1.5 5.5 Z M 8.5 1.5 L 12.5 1.5 L 12.5 5.5 L 8.5 5.5 Z M 1.5 8.5 L 5.5 8.5 L 5.5 12.5 L 1.5 12.5 Z M 8.5 8.5 L 12.5 8.5 L 12.5 12.5 L 8.5 12.5 Z",
        layers: "M 7 1.5 L 12.5 4.5 L 7 7.5 L 1.5 4.5 Z M 1.5 7 L 7 10 L 12.5 7 M 1.5 9.5 L 7 12.5 L 12.5 9.5",
        image: "M 1.5 2.5 L 12.5 2.5 L 12.5 11.5 L 1.5 11.5 Z M 1.5 9.5 L 5 6.5 L 8 9 L 10 7.5 L 12.5 9.5 M 9.4 4.8 L 9.6 4.8",
        close: "M 3.5 3.5 L 10.5 10.5 M 10.5 3.5 L 3.5 10.5",
        prev: "M 3 2.5 L 3 11.5 M 11.5 2.5 L 5 7 L 11.5 11.5 Z",
        next: "M 11 2.5 L 11 11.5 M 2.5 2.5 L 9 7 L 2.5 11.5 Z",
        play: "M 4 2 L 12 7 L 4 12 Z",
        pause: "M 4.5 2.5 L 4.5 11.5 M 9.5 2.5 L 9.5 11.5",
        left: "M 8.8 3.5 L 5.2 7 L 8.8 10.5",
        right: "M 5.2 3.5 L 8.8 7 L 5.2 10.5",
        check: "M 2.5 7.5 L 5.5 10.5 L 11.5 3.5",
        mic: "M 5 2.8 C 5 1.2 9 1.2 9 2.8 L 9 6.8 C 9 8.6 5 8.6 5 6.8 Z M 2.8 6.6 C 2.8 11.2 11.2 11.2 11.2 6.6 M 7 10.4 L 7 12.5",
        pin: "M 7 1.5 L 8.6 5 L 12.5 5.4 L 9.6 8 L 10.4 11.8 L 7 9.9 L 3.6 11.8 L 4.4 8 L 1.5 5.4 L 5.4 5 Z"
    })
    implicitWidth: 14
    implicitHeight: 14
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true
    ShapePath {
        strokeColor: icon.color
        strokeWidth: 1.25
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        scale: Qt.size(icon.width / 14, icon.height / 14)
        PathSvg { path: icon.paths[icon.name] || "" }
    }
}
