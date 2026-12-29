import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "../../services/media/EqMath.js" as EQ

// EqPoints — the points on the equaliser's line and the hand that moves them; also the pitches under it and the 0 dB line.
Item {
    id: root
    required property var host
    required property var pane
    property var curve: []
    readonly property bool dragging: hand.point >= 0

    // without a graphics card there is no picture, so the line is drawn here
    Shape {
        anchors.fill: parent
        visible: root.host.plain
        ShapePath {
            strokeColor: root.host.accent; strokeWidth: 2; fillColor: "transparent"
            PathPolyline { path: root.host.plain && root.curve.length ? root.curve.map((v, i) => Qt.point(root.pane.side + i / (root.curve.length - 1) * (root.width - 2 * root.pane.side), root.pane.base - v * root.pane.one)) : [] }
        }
    }
    Row {                                        // 0 dB
        x: root.pane.side; y: root.pane.base
        spacing: 8
        opacity: root.host.awake ? 0.3 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(400) } }
        Repeater { model: Math.max(0, Math.floor((root.width - 2 * root.pane.side) / 10)); Rectangle { width: 2; height: 1; color: root.host.ink } }
    }
    Repeater {
        model: [30, 60, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
        Text {
            required property int modelData
            x: root.pane.placeX(modelData) - width / 2
            y: root.pane.floor - height - 12
            text: modelData === 30 || modelData === 1000 ? EQ.sayHz(modelData).replace(".0", "") : modelData < 1000 ? modelData : modelData / 1000 + "k"
            color: root.host.soft
            opacity: root.host.awake ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(400) } }
            font { family: Theme.fontMono; pixelSize: root.host.tLabel }
        }
    }

    MouseArea {
        id: hand
        property int point: -1
        property bool fresh: false               // made by this press
        property var from: null                  // the point as it was, and where the hand came down
        property real downX: 0
        property real downY: 0
        property bool moved: false
        function near(x, y) {
            let best = -1, d = 26
            root.pane.points.forEach((p, i) => { const h = Math.hypot(root.pane.placeX(p[1]) - x, root.pane.base - root.pane.curveAt(p[1]) * root.pane.one - y); if (h < d) { d = h; best = i } })
            return best
        }
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: root.pane.floor
        hoverEnabled: true
        cursorShape: point >= 0 ? Qt.ClosedHandCursor : near(mouseX, mouseY) >= 0 ? Qt.OpenHandCursor : Qt.CrossCursor
        Accessible.ignored: true                 // the points take the keyboard, and the sliders do the same
        onPressed: m => {
            const i = near(m.x, m.y), f = root.pane.hzAt(m.x)
            fresh = i < 0
            point = i >= 0 ? i : root.pane.add(f, EQ.clamp((root.pane.base - m.y) / root.pane.one - root.pane.curveAt(f), -EQ.DB, EQ.DB))
            if (point < 0) return
            root.pane.picked = point
            from = root.pane.points[point].slice(); downX = m.x; downY = m.y; moved = false
        }
        onPositionChanged: m => {
            if (point < 0 || !pressed) return
            if (!moved && Math.hypot(m.x - downX, m.y - downY) < 3) return
            if (!moved && !fresh) root.pane.remember()
            moved = true
            const p = from.slice()
            p[1] = root.pane.hzAt(root.pane.placeX(from[1]) + m.x - downX)
            // a shelf's point sits half way up, so it goes twice as far as the hand
            p[2] = from[2] + (downY - m.y) / root.pane.one * (p[0] === "hill" ? 1 : 2)
            if (Math.abs(p[2]) < 0.3) p[2] = 0
            root.pane.change(point, p)
        }
        onReleased: point = -1
        onCanceled: point = -1
        onDoubleClicked: m => { const i = near(m.x, m.y); point = -1; if (i >= 0) root.pane.remove(i) }
        onWheel: w => {
            const i = near(w.x, w.y) >= 0 ? near(w.x, w.y) : root.pane.picked, p = root.pane.points[i]
            if (!p) return
            if (!still.running) root.pane.remember()
            still.restart()
            root.pane.picked = i
            root.pane.change(i, [p[0], p[1], p[2], EQ.clamp(p[3] * Math.pow(2, -w.angleDelta.y / 480), 0.3, 8)])
        }
        Timer { id: still; interval: 600 }       // one turn of the wheel is one step to undo
    }

    Repeater {
        model: root.pane.points.length
        Item {
            id: dot
            required property int index
            readonly property var p: root.pane.points[index] ?? ["hill", 1000, 0, 1]
            readonly property bool on: root.pane.picked === index
            readonly property string says: EQ.sayHz(p[1]) + (EQ.cuts(p[0]) ? "" : "  " + EQ.sayDb(p[2]))
            x: root.pane.placeX(p[1]); y: root.pane.base - root.pane.curveAt(p[1]) * root.pane.one
            opacity: !EqualiserService.on ? 0.35 : root.host.awake || activeFocus ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(400) } }
            activeFocusOnTab: true
            onActiveFocusChanged: if (activeFocus) root.pane.picked = index
            Accessible.role: Accessible.Slider
            Accessible.name: qsTr("Point %1: %2").arg(index + 1).arg(says)
            Accessible.onIncreaseAction: nudge(0, 0.5)
            Accessible.onDecreaseAction: nudge(0, -0.5)
            function nudge(x, db) { if (!still.running) root.pane.remember(); still.restart(); root.pane.change(index, [p[0], EQ.clamp(p[1] * Math.pow(2, x / 12), EQ.LOWEST, EQ.HIGHEST), p[2] + db, p[3]]) }
            Keys.onPressed: e => {
                root.host.wake()
                if (e.key === Qt.Key_Left) nudge(-1, 0)
                else if (e.key === Qt.Key_Right) nudge(1, 0)
                else if (e.key === Qt.Key_Up) nudge(0, 0.5)
                else if (e.key === Qt.Key_Down) nudge(0, -0.5)
                else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) root.pane.remove(index)
                else return
                e.accepted = true
            }
            Rectangle {
                readonly property real size: dot.on ? 20 : 14
                x: -size / 2; y: -size / 2; width: size; height: size; radius: size / 2
                color: dot.on ? root.host.ink : root.host.ground
                border.width: 2; border.color: root.host.ink
                FocusRing { shown: dot.activeFocus; controlRadius: parent.width / 2 }
            }
            Rectangle {
                visible: dot.on
                x: Math.max(8 - dot.x, Math.min(root.width - 8 - width - dot.x, -width / 2)); y: dot.y > 160 * root.host.k ? -height - 20 : 20
                width: tag.implicitWidth + 16; height: tag.implicitHeight + 8
                radius: Theme.corner(4)
                color: Qt.alpha(root.host.ground, 0.85)
                Text { id: tag; anchors.centerIn: parent; text: dot.says; color: root.host.ink; font { family: Theme.fontMono; pixelSize: root.host.tMeta; features: { "tnum": 1 } } }
            }
        }
    }
}
