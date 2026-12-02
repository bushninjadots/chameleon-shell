import QtQuick
import QtQuick.Shapes
import qs.services

// LineIcon — a 1.25px stroked icon on a 14×14 grid (GPU path), so icons never depend on font glyph coverage.
// Named shapes: "region" (corner brackets), "lens" (magnifier), "note" (music note), "bento" (2×2 tiles).
Shape {
    id: icon
    property string name: "region"
    property color color: Theme.text
    readonly property var paths: ({
        region: "M 0 4 L 0 0 L 4 0 M 10 0 L 14 0 L 14 4 M 14 10 L 14 14 L 10 14 M 4 14 L 0 14 L 0 10",
        lens: "M 6 1 C 9 1 11 3 11 6 C 11 9 9 11 6 11 C 3 11 1 9 1 6 C 1 3 3 1 6 1 Z M 9.5 9.5 L 14 14",
        bento: "M 0 0 L 6 0 L 6 6 L 0 6 Z M 8 0 L 14 0 L 14 6 L 8 6 Z M 0 8 L 6 8 L 6 14 L 0 14 Z M 8 8 L 14 8 L 14 14 L 8 14 Z",
        note: "M 5 12 C 5 13.5 3.5 14 2.5 14 C 1.5 14 0.5 13.5 0.5 12.5 C 0.5 11.5 1.5 11 2.5 11 C 3.5 11 5 11.5 5 12 Z M 5 12 L 5 1 L 13 0 L 13 3 L 5 4",
        wifi: "M 1 5.5 C 4.5 2.5 9.5 2.5 13 5.5 M 3.5 8.5 C 5.5 6.8 8.5 6.8 10.5 8.5 M 6.4 11.5 L 7.6 11.5",
        vol: "M 1.5 5.2 L 4.2 5.2 L 7.8 2.2 L 7.8 11.8 L 4.2 8.8 L 1.5 8.8 Z M 10.2 4.8 C 11.6 6 11.6 8 10.2 9.2 M 12 3.2 C 14 5.2 14 8.8 12 10.8",
        volMute: "M 1.5 5.2 L 4.2 5.2 L 7.8 2.2 L 7.8 11.8 L 4.2 8.8 L 1.5 8.8 Z M 10 5 L 13.5 9 M 13.5 5 L 10 9",
        bell: "M 3.2 6.2 C 3.2 3.8 4.8 2 7 2 C 9.2 2 10.8 3.8 10.8 6.2 C 10.8 8.8 11.8 9.8 12.5 10.4 L 1.5 10.4 C 2.2 9.8 3.2 8.8 3.2 6.2 Z M 5.6 12.2 C 6.2 13 7.8 13 8.4 12.2",
        gear: "M 7 4.8 C 8.2 4.8 9.2 5.8 9.2 7 C 9.2 8.2 8.2 9.2 7 9.2 C 5.8 9.2 4.8 8.2 4.8 7 C 4.8 5.8 5.8 4.8 7 4.8 Z M 7 1.2 L 7 2.8 M 7 11.2 L 7 12.8 M 1.2 7 L 2.8 7 M 11.2 7 L 12.8 7 M 2.9 2.9 L 4 4 M 10 10 L 11.1 11.1 M 11.1 2.9 L 10 4 M 4 10 L 2.9 11.1",
        chevron: "M 3.5 5.2 L 7 8.8 L 10.5 5.2",
        agents: "M 1.5 2.5 L 12.5 2.5 L 12.5 11.5 L 1.5 11.5 Z M 4.2 5.8 L 9.8 5.8 M 4.2 8.4 L 7.8 8.4",
        stash: "M 1.5 4 L 4 1.5 L 10 1.5 L 12.5 4 L 12.5 12 L 1.5 12 Z M 1.5 4 L 12.5 4 M 5.5 7 L 8.5 7",
        download: "M 7 1 L 7 9 M 3.5 6 L 7 9.5 L 10.5 6 M 1.5 12.5 L 12.5 12.5",
        book: "M 2 2.5 L 7 3.5 L 12 2.5 L 12 11.5 L 7 12.5 L 2 11.5 Z M 7 3.5 L 7 12.5"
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
