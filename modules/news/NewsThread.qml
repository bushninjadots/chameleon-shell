pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services

// NewsThread — the voice as a small thread, for the quiet pill: one bright line and two that trail behind it. Flat while nothing moves.
Item {
    id: root
    property bool here: true
    readonly property bool moves: here && NewsVoice.now !== null && !NewsVoice.still
    function points(k) {
        const out = [], half = width / 2, mid = height / 2, t = moves ? NewsVoice.time : 0
        const v = moves ? [0, 1, 2, 3].map(j => [0, 1, 2, 3].map(a => NewsVoice.level(j * 2, a * 0.03 + k * 0.035))) : null
        for (let i = 0; i <= 28; i++) {
            const u = i / 14 - 1, q = u * half, e = Math.pow(1 - u * u, 1.5), a = Math.min(2.999, Math.abs(u) * 3), f = Math.floor(a)
            let s = 0
            if (v) for (let j = 0; j < 4; j++) s += (v[j][f] + (v[j][f + 1] - v[j][f]) * (a - f)) * Math.sin(q * (0.22 + j * 0.17) + t * (17 + j * 7) + k * 1.3)
            out.push(Qt.point(half + q, mid + Math.max(-mid, Math.min(mid, s * e * height * 0.24))))
        }
        return out
    }
    Accessible.ignored: true
    component Thread: ShapePath {
        property int back: 0
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        PathPolyline { path: root.points(back) }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Thread { back: 2; strokeWidth: 1.1; strokeColor: Qt.rgba(Theme.prismSecondary.r, Theme.prismSecondary.g, Theme.prismSecondary.b, 0.4) }
        Thread { back: 1; strokeWidth: 1.1; strokeColor: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.8) }
        Thread { strokeWidth: 1.4; strokeColor: Theme.text }
    }
}
