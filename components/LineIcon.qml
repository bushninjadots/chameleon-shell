import QtQuick
import QtQuick.Shapes
import qs.services

// LineIcon — a 1.25px stroked icon on a 14×14 grid (GPU path), so icons never depend on font glyph coverage.
// Every bar module draws from this set; keep new shapes on the same grid and stroke so the row reads as one family.
Shape {
    id: icon
    property string name: "region"
    property color color: Theme.text
    property color fill: "transparent"     // filled shapes (Like on, the play triangle); stroke-only by default
    readonly property var paths: ({
        // chrome / window
        region: "M 0 4 L 0 0 L 4 0 M 10 0 L 14 0 L 14 4 M 14 10 L 14 14 L 10 14 M 4 14 L 0 14 L 0 10",
        panels: "M 1.5 2.5 L 12.5 2.5 L 12.5 11.5 L 1.5 11.5 Z M 5.5 2.5 L 5.5 11.5",
        apps: "M 1.5 1.5 L 5.5 1.5 L 5.5 5.5 L 1.5 5.5 Z M 8.5 1.5 L 12.5 1.5 L 12.5 5.5 L 8.5 5.5 Z M 1.5 8.5 L 5.5 8.5 L 5.5 12.5 L 1.5 12.5 Z M 8.5 8.5 L 12.5 8.5 L 12.5 12.5 L 8.5 12.5 Z",
        bento: "M 0 0 L 6 0 L 6 6 L 0 6 Z M 8 0 L 14 0 L 14 6 L 8 6 Z M 0 8 L 6 8 L 6 14 L 0 14 Z M 8 8 L 14 8 L 14 14 L 8 14 Z",

        // status
        lens: "M 6 1 C 9 1 11 3 11 6 C 11 9 9 11 6 11 C 3 11 1 9 1 6 C 1 3 3 1 6 1 Z M 9.5 9.5 L 14 14",
        wifi: "M 1 5.5 C 4.5 2.5 9.5 2.5 13 5.5 M 3.5 8.5 C 5.5 6.8 8.5 6.8 10.5 8.5 M 6.4 11.5 L 7.6 11.5",
        bt: "M 4 4 L 10 10 L 7 12.5 L 7 1.5 L 10 4 L 4 10",
        moon: "M 10.8 8.8 C 9.8 10.6 7.8 11.8 5.6 11.4 C 3.4 11 2 9 2.2 6.8 C 2.4 4.6 4.1 2.8 6.3 2.5 C 5.5 4.2 5.9 6.3 7.3 7.6 C 8.3 8.5 9.6 8.9 10.8 8.8 Z",
        coffee: "M 2.5 5.5 L 10 5.5 L 9.5 10.5 C 9.3 11.6 8.4 12.2 7.2 12.2 L 5.3 12.2 C 4.1 12.2 3.2 11.6 3 10.5 Z M 10 6.5 L 11.5 6.5 C 12.2 6.5 12.6 7.1 12.6 7.8 C 12.6 8.6 12.1 9.2 11.4 9.2 L 9.7 9.2 M 4.8 2.2 L 4.8 3.8 M 7.6 2.2 L 7.6 3.8",
        shield: "M 7 1.6 L 12 3.6 L 12 7.2 C 12 10 9.9 11.8 7 12.7 C 4.1 11.8 2 10 2 7.2 L 2 3.6 Z",
        plane: "M 12.5 2 L 8.6 6.2 L 11.8 11.8 L 10.3 12.2 L 6.9 7.8 L 4.4 9.9 L 4.7 12 L 3.5 12.3 L 2.7 9.8 L 1.5 9.1 L 1.9 7.9 L 3.8 8.3 L 5.9 5.9 L 1.8 3.2 L 2.4 1.9 L 7.7 4.4 L 11.6 1.5 Z",
        vol: "M 1.5 5.2 L 4.2 5.2 L 7.8 2.2 L 7.8 11.8 L 4.2 8.8 L 1.5 8.8 Z M 10.2 4.8 C 11.6 6 11.6 8 10.2 9.2 M 12 3.2 C 14 5.2 14 8.8 12 10.8",
        volMute: "M 1.5 5.2 L 4.2 5.2 L 7.8 2.2 L 7.8 11.8 L 4.2 8.8 L 1.5 8.8 Z M 10 5 L 13.5 9 M 13.5 5 L 10 9",
        wave: "M 1.5 6 L 1.5 8 M 4 4 L 4 10 M 6.5 2.5 L 6.5 11.5 M 9 4 L 9 10 M 11.5 6 L 11.5 8",
        bell: "M 3.2 6.2 C 3.2 3.8 4.8 2 7 2 C 9.2 2 10.8 3.8 10.8 6.2 C 10.8 8.8 11.8 9.8 12.5 10.4 L 1.5 10.4 C 2.2 9.8 3.2 8.8 3.2 6.2 Z M 5.6 12.2 C 6.2 13 7.8 13 8.4 12.2",
        gear: "M 1.5 4 L 12.5 4 M 1.5 7 L 12.5 7 M 1.5 10 L 12.5 10 M 4.5 2.3 L 4.5 5.7 M 9.5 5.3 L 9.5 8.7 M 6.5 8.3 L 6.5 11.7",
        clock: "M 7 2 C 9.8 2 12 4.2 12 7 C 12 9.8 9.8 12 7 12 C 4.2 12 2 9.8 2 7 C 2 4.2 4.2 2 7 2 Z M 7 4.4 L 7 7.2 L 9.2 8.6",
        power: "M 7 1.4 L 7 6.6 M 4 3.1 C 2.6 4.3 1.8 5.9 1.8 7.5 C 1.8 10.4 4.1 12.7 7 12.7 C 9.9 12.7 12.2 10.4 12.2 7.5 C 12.2 5.9 11.4 4.3 10 3.1",
        lock: "M 3 6.5 L 11 6.5 L 11 12.2 L 3 12.2 Z M 4.8 6.5 L 4.8 4.4 C 4.8 2.8 5.8 1.8 7 1.8 C 8.2 1.8 9.2 2.8 9.2 4.4 L 9.2 6.5",
        logout: "M 5.5 2 L 2.5 2 L 2.5 12 L 5.5 12 M 6 7 L 12 7 M 9.5 4.2 L 12.2 7 L 9.5 9.8",
        sun: "M 7 4.4 C 8.4 4.4 9.6 5.6 9.6 7 C 9.6 8.4 8.4 9.6 7 9.6 C 5.6 9.6 4.4 8.4 4.4 7 C 4.4 5.6 5.6 4.4 7 4.4 Z M 7 1.4 L 7 2.8 M 7 11.2 L 7 12.6 M 1.4 7 L 2.8 7 M 11.2 7 L 12.6 7 M 3 3 L 4 4 M 10 10 L 11 11 M 11 3 L 10 4 M 4 10 L 3 11",

        // objects / actions
        note: "M 5 12 C 5 13.5 3.5 14 2.5 14 C 1.5 14 0.5 13.5 0.5 12.5 C 0.5 11.5 1.5 11 2.5 11 C 3.5 11 5 11.5 5 12 Z M 5 12 L 5 1 L 13 0 L 13 3 L 5 4",
        record: "M 7 2.4 C 9.5 2.4 11.6 4.5 11.6 7 C 11.6 9.5 9.5 11.6 7 11.6 C 4.5 11.6 2.4 9.5 2.4 7 C 2.4 4.5 4.5 2.4 7 2.4 Z M 7 5.2 C 8 5.2 8.8 6 8.8 7 C 8.8 8 8 8.8 7 8.8 C 6 8.8 5.2 8 5.2 7 C 5.2 6 6 5.2 7 5.2 Z",
        tray: "M 1.5 8 L 4.4 8 L 5.4 10 L 8.6 10 L 9.6 8 L 12.5 8 M 1.5 8 L 2.6 3 L 11.4 3 L 12.5 8 M 1.5 8 L 1.5 12 L 12.5 12 L 12.5 8",
        bars: "M 1.5 9 L 4.5 9 L 4.5 12 L 1.5 12 Z M 5.5 6 L 8.5 6 L 8.5 12 L 5.5 12 Z M 9.5 3 L 12.5 3 L 12.5 12 L 9.5 12 Z",
        camera: "M 1.8 5 L 4.4 5 L 5.4 3 L 8.6 3 L 9.6 5 L 12.2 5 L 12.2 11.6 L 1.8 11.6 Z M 7 6.2 C 8.4 6.2 9.5 7.3 9.5 8.7 C 9.5 10.1 8.4 11.2 7 11.2 C 5.6 11.2 4.5 10.1 4.5 8.7 C 4.5 7.3 5.6 6.2 7 6.2 Z",
        download: "M 7 1 L 7 9 M 3.5 6 L 7 9.5 L 10.5 6 M 1.5 12.5 L 12.5 12.5",
        book: "M 2 2.5 L 7 3.5 L 12 2.5 L 12 11.5 L 7 12.5 L 2 11.5 Z M 7 3.5 L 7 12.5",
        stash: "M 1.5 4 L 4 1.5 L 10 1.5 L 12.5 4 L 12.5 12 L 1.5 12 Z M 1.5 4 L 12.5 4 M 5.5 7 L 8.5 7",
        agents: "M 2 4.5 L 8 4.5 L 8 11.5 L 2 11.5 Z M 5 2 L 12 2 L 12 9 M 4 7 L 6 7 M 4 9.5 L 6 9.5",

        // small marks
        chevron: "M 3.5 5.2 L 7 8.8 L 10.5 5.2",
        close: "M 3.5 3.5 L 10.5 10.5 M 10.5 3.5 L 3.5 10.5",
        plus: "M 7 2 L 7 12 M 2 7 L 12 7",
        minus: "M 2 7 L 12 7",
        dots: "M 3 7 L 3 7 M 7 7 L 7 7 M 11 7 L 11 7",
        grip: "M 5 3.5 L 5 3.5 M 9 3.5 L 9 3.5 M 5 7 L 5 7 M 9 7 L 9 7 M 5 10.5 L 5 10.5 M 9 10.5 L 9 10.5",
        check: "M 2.5 7.5 L 5.5 10.5 L 11.5 3.5",

        // media transport (Inkform Music)
        play: "M 4 2.5 L 11.5 7 L 4 11.5 Z",
        pause: "M 4.5 2.5 L 4.5 11.5 M 9.5 2.5 L 9.5 11.5",
        next: "M 2.5 2.5 L 9 7 L 2.5 11.5 Z M 11.5 2.5 L 11.5 11.5",
        prev: "M 11.5 2.5 L 5 7 L 11.5 11.5 Z M 2.5 2.5 L 2.5 11.5",
        back: "M 4 3 C 5 2.3 6 2 7 2 C 9.8 2 12 4.2 12 7 C 12 9.8 9.8 12 7 12 C 4.2 12 2 9.8 2 7 M 4 0.8 L 4 3.2 L 6.4 3.2",
        fwd: "M 10 3 C 9 2.3 8 2 7 2 C 4.2 2 2 4.2 2 7 C 2 9.8 4.2 12 7 12 C 9.8 12 12 9.8 12 7 M 10 0.8 L 10 3.2 L 7.6 3.2",
        shuffle: "M 1.5 4 L 4 4 C 7 4 7 10 10 10 L 12.5 10 M 1.5 10 L 4 10 C 7 10 7 4 10 4 L 12.5 4 M 11 2.5 L 12.5 4 L 11 5.5 M 11 8.5 L 12.5 10 L 11 11.5",
        repeat: "M 2 6 L 2 5 C 2 4 3 3.5 4 3.5 L 11.5 3.5 M 10 2 L 11.5 3.5 L 10 5 M 12 8 L 12 9 C 12 10 11 10.5 10 10.5 L 2.5 10.5 M 4 12 L 2.5 10.5 L 4 9",
        repeatOne: "M 2 6 L 2 5 C 2 4 3 3.5 4 3.5 L 11.5 3.5 M 10 2 L 11.5 3.5 L 10 5 M 12 8 L 12 9 C 12 10 11 10.5 10 10.5 L 2.5 10.5 M 4 12 L 2.5 10.5 L 4 9 M 6.3 6.2 L 7 5.6 L 7 8.6",
        heart: "M 7 12 C 3 9 1.5 7 1.5 5 C 1.5 3.3 2.8 2 4.4 2 C 5.6 2 6.5 2.7 7 3.6 C 7.5 2.7 8.4 2 9.6 2 C 11.2 2 12.5 3.3 12.5 5 C 12.5 7 11 9 7 12 Z"
    })
    implicitWidth: 14
    implicitHeight: 14
    preferredRendererType: Shape.CurveRenderer
    Accessible.ignored: true
    ShapePath {
        strokeColor: icon.color
        strokeWidth: 1.25
        fillColor: icon.fill
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        scale: Qt.size(icon.width / 14, icon.height / 14)
        PathSvg { path: icon.paths[icon.name] || "" }
    }
}
