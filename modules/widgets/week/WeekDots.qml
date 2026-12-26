pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WeekDots — the dots of a week: filled ones are games, rings are music. When the week changes every dot drifts like ink
// to its place in the other one (`inked`), and it stands still and sharp the rest of the time.
Item {
    id: field
    required property var host
    property bool inked: false
    property var from: []
    property var into: []
    property real q: 1
    readonly property int count: q < 1 ? Math.max(from.length, into.length) : into.length

    function show(list, move) {
        if (move && inked && visible && (into.length || list.length)) { flow.stop(); from = into; q = 0; into = list; flow.start() }
        else { flow.stop(); from = []; into = list; q = 1 }
    }
    onInkedChanged: if (!inked) flow.complete()
    NumberAnimation { id: flow; target: field; property: "q"; from: 0; to: 1; duration: Theme.animMs(850) }

    Repeater {
        model: field.count
        Rectangle {
            id: dot
            required property int index
            readonly property var b: field.into[index] ?? null
            readonly property var a: field.from[index] ?? null
            readonly property var spot: b || a
            // three numbers of its own: when it leaves, how far aside, how far up
            readonly property real r1: Math.abs(Math.sin(index * 127.1) * 43758.5) % 1
            readonly property real r2: Math.abs(Math.sin(index * 311.7) * 24634.6) % 1
            readonly property real step: { const t = Math.max(0, Math.min(1, (field.q - r1 * 0.3) / 0.7)); return t * t * (3 - 2 * t) }
            readonly property real away: Math.sin(step * Math.PI) * InkLevel.share
            readonly property real x0: a ? a.x : b ? b.x + (r1 - 0.5) * 90 : 0
            readonly property real y0: a ? a.y : b ? b.y - 60 - r2 * 70 : 0
            readonly property real x1: b ? b.x : a ? a.x + (r1 - 0.5) * 90 : 0
            readonly property real y1: b ? b.y : a ? a.y + 60 + r2 * 70 : 0
            readonly property int tone: step < 0.5 && a ? a.tone : spot ? spot.tone : 0
            readonly property bool ring: tone >= 3      // 4: a ring in the first colour (the Your songs widget)
            readonly property color ink: tone === 4 ? field.host.tones[0] : tone === 3 ? field.host.words : field.host.tones[tone]
            width: spot ? (a && b ? a.size + (b.size - a.size) * step : spot.size) * (1 - away * 0.3) : 0
            height: width; radius: width / 2
            x: x0 + (x1 - x0) * step + Math.sin(r1 * 6.3 + step * 4) * 34 * away - width / 2
            y: y0 + (y1 - y0) * step + ((r2 - 0.5) * 70 - 12) * away - height / 2
            opacity: (a ? 1 : step) * (b ? 1 : 1 - step) * (field.host.over >= 0 && spot && spot.day !== field.host.over ? 0.35 : 1)
            color: ring ? "transparent" : ink
            border { width: ring ? Math.max(1.3, width * 0.2) : 0; color: ink }
            antialiasing: true
            Rectangle {   // on a mixed wallpaper: a rim that keeps it apart
                visible: field.host.contour
                z: -1
                anchors { fill: parent; margins: -1.5 }
                radius: width / 2
                color: "transparent"
                border { width: 1.5; color: Qt.alpha(field.host.contourColor, 0.6) }
            }
        }
    }
}
