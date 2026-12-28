pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.bento
import "../../services/radio/RadioLogic.js" as Logic

// RadioDial — the tuning strip. Drag it, scroll it or use the arrow keys: between stations there is static, and sometimes someone.
Item {
    id: dial
    property var stations: []
    property var met: []
    property real low: 86
    property real high: 109
    property real value: 88.1
    property real held: -1                       // where you put it, until the station says the same; -1: nowhere
    readonly property real shown: held >= 0 ? held : value
    signal tuned(real f)
    implicitHeight: 30 + Math.ceil(Theme.sizeSm * 1.4)
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Tuning, %1 MHz").arg(Logic.freq(shown))
    Accessible.onIncreaseAction: nudge(0.1)
    Accessible.onDecreaseAction: nudge(-0.1)
    Keys.onLeftPressed: nudge(-0.1)
    Keys.onRightPressed: nudge(0.1)
    function put(f) {
        const to = Math.max(low, Math.min(high, Math.round(f * 10) / 10))
        settle.restart()
        if (Math.abs(to - shown) < 0.05) return
        held = to
        dial.tuned(to)
    }
    function nudge(d) { put(shown + d) }
    function at(f) { return Logic.dialX(f, low, high, width) }
    onValueChanged: if (!hit.pressed && Math.abs(value - held) < 0.05) held = -1
    Timer { id: settle; interval: 700; onTriggered: if (hit.pressed) restart(); else dial.held = -1 }

    FocusRing { shown: dial.activeFocus; controlRadius: Theme.corner(4) }
    Repeater {
        model: Math.max(0, Math.round((dial.high - dial.low) * 2) + 1)
        Rectangle {
            required property int index
            readonly property real f: dial.low + index / 2
            readonly property int rank: f % 5 === 0 ? 2 : f % 1 === 0 ? 1 : 0
            x: Math.round(Math.min(dial.width - 1, dial.at(f)))
            y: 14 - height
            width: 1
            height: [4, 8, 13][rank]
            color: rank === 2 ? Theme.textSecondary : Theme.hairline
        }
    }
    Repeater {
        model: dial.stations
        Item {
            id: mark
            required property var modelData
            readonly property bool found: dial.met.indexOf(modelData.id) >= 0
            readonly property bool here: Math.abs(dial.shown - mark.modelData.f) < 0.2
            x: Math.round(Math.max(0, Math.min(dial.width - width, dial.at(modelData.f) - width / 2)))
            y: 19
            width: name.implicitWidth
            height: dial.height - y
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 6; height: 6; radius: width / 2; color: mark.found ? Theme.text : "transparent"; border.width: 1; border.color: mark.found ? Theme.text : Theme.textSecondary }
            BentoLabel {
                id: name
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                text: Logic.freq(mark.modelData.f).replace(/\.0$/, "")
                font.letterSpacing: 0
                font.weight: mark.here ? Font.Bold : Font.Medium
                color: mark.here ? Theme.text : Theme.textSecondary
            }
        }
    }
    Rectangle { x: Math.round(dial.at(dial.shown)) - 1; width: 2; height: 26; radius: 1; color: Theme.signal }
    MouseArea {
        id: hit
        property real carry: 0
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: e => dial.put(Logic.dialF(e.x, dial.low, dial.high, width))
        onPositionChanged: e => { if (pressed) dial.put(Logic.dialF(e.x, dial.low, dial.high, width)) }
        // let go close to a station and it falls into place
        onReleased: { const s = Logic.nearest(dial.stations, dial.shown); if (s && Math.abs(s.f - dial.shown) < 0.55) dial.put(s.f) }
        onWheel: e => {
            carry += (e.angleDelta.y || e.angleDelta.x) / 60          // a notch is 0.2 MHz, a touchpad moves as smoothly
            const n = Math.trunc(carry)
            if (n) { carry -= n; dial.nudge(n * 0.1) }
        }
    }
}
