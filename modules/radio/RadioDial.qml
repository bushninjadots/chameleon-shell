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
    readonly property real shown: hit.pressed ? hit.held : value
    signal tuned(real f)
    implicitHeight: 42
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Tuning, %1 MHz").arg(Logic.freq(shown))
    Accessible.onIncreaseAction: nudge(0.1)
    Accessible.onDecreaseAction: nudge(-0.1)
    Keys.onLeftPressed: nudge(-0.1)
    Keys.onRightPressed: nudge(0.1)
    function nudge(d) { dial.tuned(Math.max(low, Math.min(high, Math.round((value + d) * 10) / 10))) }
    function at(f) { return Logic.dialX(f, low, high, width) }

    FocusRing { shown: dial.activeFocus; controlRadius: Theme.corner(4) }
    Repeater {
        model: Math.max(0, Math.round(dial.high - dial.low) + 1)
        Rectangle {
            required property int index
            readonly property bool major: (dial.low + index) % 5 === 0
            x: Math.round(Math.min(dial.width - 1, dial.at(dial.low + index)))
            y: 2
            width: 1
            height: major ? 12 : 7
            color: major ? Theme.textSecondary : Theme.hairline
        }
    }
    Repeater {
        model: dial.stations
        Item {
            id: mark
            required property var modelData
            readonly property bool found: dial.met.indexOf(modelData.id) >= 0
            x: dial.at(modelData.f) - width / 2
            y: 16
            width: 40; height: 26
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 5; height: 5; radius: width / 2; color: mark.found ? Theme.text : "transparent"; border.width: 1; border.color: Theme.textSecondary }
            BentoLabel {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                text: Logic.freq(mark.modelData.f)
                font.pixelSize: Theme.sizeXs
                color: Math.abs(dial.shown - mark.modelData.f) < 0.2 ? Theme.text : Theme.textSecondary
            }
        }
    }
    Rectangle { x: Math.round(dial.at(dial.shown)) - 1; width: 2; height: 24; color: Theme.signal }
    MouseArea {
        id: hit
        property real held: dial.value
        function move(x) { held = Logic.dialF(x, dial.low, dial.high, width); dial.tuned(held) }
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: e => move(e.x)
        onPositionChanged: e => { if (pressed) move(e.x) }
        // let go close to a station and it falls into place
        onReleased: { const s = Logic.nearest(dial.stations, held); if (s && Math.abs(s.f - held) < 0.5) dial.tuned(s.f) }
        onWheel: e => { const d = e.angleDelta.y || e.angleDelta.x; if (d) dial.nudge(d > 0 ? 0.2 : -0.2) }
    }
}
