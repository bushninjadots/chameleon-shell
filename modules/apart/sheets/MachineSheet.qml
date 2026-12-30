pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../ApartMath.js" as AM

// MachineSheet — the plate behind the picture: a clock whose hands are when the screen goes dark, locks and sleeps, and the
// lines that lead away from it.
Item {
    id: root
    property var sheet: null
    readonly property real k: width / 1000
    readonly property var cx: 270 * k
    readonly property var cy: height / 2
    readonly property real r: Math.min(214 * k, height * 0.36)
    function said(s) { return s <= 0 ? qsTr("never") : s % 60 ? qsTr("%1 s").arg(s) : qsTr("%1 min").arg(s / 60) }
    readonly property bool live: sheet !== null && sheet.mine && !IdleService.theirs
    // who runs these times: us, a setup of your own, or nobody
    readonly property bool idle: IdleService.theirs || (IdleService.state !== "" && !IdleService.works)
    readonly property string hint: IdleService.theirs ? qsTr("You have an idle setup of your own, so these times are set there.") : idle ? qsTr("Nothing runs these times yet, so the screen stays on. The words say why.")
        : qsTr("Turn a hand to change when that happens. The thread does not hold these; turn it back instead.")
    readonly property real px: sheet ? sheet.px : 1
    property string held: ""               // the hand you turn, and the minutes it points at
    property int minutes: 0
    function valueOf(h) { return held === h.k ? minutes * 60 : times[h.k] }
    function put(k, m) { IdleService.set(k, Math.max(0, Math.min(59, m)) * 60) }
    onLiveChanged: if (sheet !== null && sheet.mine) IdleService.check()
    // the hands stay the same ones while their times change, or the keyboard would lose them
    readonly property var times: ({ suspend: IdleService.suspend, screen_off: IdleService.screenOff, lock: IdleService.lock })
    function by(k, n) { const v = AM.minuteBy(times[k], n); if (v !== times[k]) IdleService.set(k, v) }
    readonly property var hands: [
        { k: "suspend", t: qsTr("Sleeps"), len: 0.46, w: 7, c: Theme.textSecondary },
        { k: "screen_off", t: qsTr("Screen off"), len: 0.62, w: 7, c: Theme.text },
        { k: "lock", t: qsTr("Locks"), len: 0.78, w: 11, c: Theme.signal }
    ]

    Rectangle { anchors.fill: parent; antialiasing: true; color: Theme.surface }
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeColor: Qt.alpha(Theme.signal, 0.28); strokeWidth: 2 * root.k; fillColor: "transparent"
            PathSvg {
                path: {
                    const k = root.k, h = root.height, w = root.width
                    let s = ""
                    for (let i = 0; i < 9; i++) s += `M ${(560 + i * 14) * k} 0 V ${(40 + i * 9) * k} L ${(620 + i * 24) * k} ${(84 + i * 14) * k} H ${w} `
                    for (let i = 0; i < 6; i++) s += `M ${(520 + i * 16) * k} ${h} V ${h - (50 + i * 10) * k} L ${(580 + i * 20) * k} ${h - (90 + i * 16) * k} H ${w} `
                    return s
                }
            }
        }
    }
    Repeater {
        model: 4
        Rectangle { required property int index; x: (index % 2 ? root.width - 34 * root.k : 14 * root.k); y: index > 1 ? root.height - 34 * root.k : 14 * root.k; width: 20 * root.k; height: width; radius: width / 2; color: Theme.elevated; border.width: 1.5 * root.k; border.color: Theme.textSecondary; antialiasing: true
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.7; height: 2 * root.k; rotation: 45; color: Theme.textSecondary; antialiasing: true } }
    }
    Rectangle { x: root.cx - root.r; y: root.cy - root.r; width: 2 * root.r; height: width; radius: width / 2; color: Theme.base; border.width: 2 * root.k; border.color: Theme.outline; antialiasing: true }
    Repeater {
        model: 60
        Item {
            required property int index
            readonly property bool five: index % 5 === 0
            x: root.cx; y: root.cy; rotation: index * 6
            Rectangle { x: -width / 2; y: -root.r * 0.94; width: (parent.five ? 3 : 1.5) * root.k; height: root.r * (parent.five ? 0.09 : 0.05); color: parent.five ? Theme.text : Theme.textSecondary; antialiasing: true }
        }
    }
    Repeater {
        model: 6
        Text {
            required property int index
            readonly property real a: (index * 60 - 90) * Math.PI / 180
            x: root.cx + Math.cos(a) * root.r * 0.72 - width / 2; y: root.cy + Math.sin(a) * root.r * 0.72 - height / 2
            text: index ? index * 10 : qsTr("never")
            color: Theme.textSecondary
            font { family: Theme.font; pixelSize: Math.round(Theme.sizeXl * root.k) }
        }
    }
    Repeater {
        model: root.hands
        Item {
            id: hand
            required property var modelData
            x: root.cx; y: root.cy
            rotation: AM.handAt(root.valueOf(modelData))
            opacity: root.idle ? 0.35 : 1
            Behavior on rotation { enabled: root.held === ""; RotationAnimation { duration: Theme.animMs(260); direction: RotationAnimation.Shortest; easing.type: Easing.OutCubic } }
            Rectangle { x: -width / 2; y: -height; width: hand.modelData.w * root.k; height: root.r * hand.modelData.len; radius: width / 2; color: hand.modelData.c; antialiasing: true }
            Rectangle {                 // its tip, to turn it by
                id: tip
                width: 30 * root.px; height: width; x: -width / 2; y: -root.r * hand.modelData.len - height * 0.35; radius: width / 2; antialiasing: true
                visible: root.live
                color: turner.containsMouse || turner.pressed || activeFocus ? hand.modelData.c : Theme.base
                border.width: 3 * root.px; border.color: hand.modelData.c
                activeFocusOnTab: root.live || activeFocus
                Accessible.role: Accessible.Slider
                Accessible.name: hand.modelData.t
                Accessible.description: root.said(root.times[hand.modelData.k])
                Accessible.onIncreaseAction: root.by(hand.modelData.k, 1)
                Accessible.onDecreaseAction: root.by(hand.modelData.k, -1)
                Keys.onRightPressed: root.by(hand.modelData.k, 1)
                Keys.onUpPressed: root.by(hand.modelData.k, 1)
                Keys.onLeftPressed: root.by(hand.modelData.k, -1)
                Keys.onDownPressed: root.by(hand.modelData.k, -1)
                MouseArea {
                    id: turner
                    property int was: 0
                    anchors.fill: parent
                    hoverEnabled: true; preventStealing: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    Accessible.ignored: true
                    onPressed: { tip.forceActiveFocus(); was = Math.min(59, Math.round(root.times[hand.modelData.k] / 60)); root.minutes = was; root.held = hand.modelData.k }
                    onPositionChanged: e => { if (pressed) { const p = mapToItem(root, e.x, e.y); root.minutes = AM.minuteAt(p.x - root.cx, p.y - root.cy) } }
                    onReleased: { if (root.minutes !== was) root.put(hand.modelData.k, root.minutes); root.held = "" }
                    onCanceled: root.held = ""
                }
            }
        }
    }
    Rectangle { x: root.cx - width / 2; y: root.cy - width / 2; width: 28 * root.k; height: width; radius: width / 2; color: Theme.signal; antialiasing: true }
    Column {
        x: 600 * root.k; anchors.verticalCenter: parent.verticalCenter; spacing: 14 * root.k
        Repeater {
            model: root.hands.slice().reverse()
            Row {
                required property var modelData
                spacing: 14 * root.k
                Rectangle { width: 26 * root.k; height: 5 * root.k; radius: height / 2; anchors.verticalCenter: parent.verticalCenter; color: parent.modelData.c; antialiasing: true }
                Text { text: parent.modelData.t; width: 150 * root.k; color: Theme.text; font { family: Theme.font; pixelSize: Math.round(Theme.sizeXl * root.k) } }
                Text { text: root.said(root.valueOf(parent.modelData)); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Math.round(Theme.sizeXl * root.k) } }
            }
        }
    }
}
