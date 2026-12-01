import QtQuick
import qs.services
import "../../components/MotionText.js" as MT

// RollingLabel (inspiration round 2, R2) — a bar readout whose changed digits roll like a counter: the old digit
// leaves, the new one arrives from below when the number grows (above when it shrinks), the rightmost changed digit
// landing last. Only digits that changed move; a length change swaps instantly (no width jump). Translate only,
// clipped to the cell while rolling; nothing runs at rest; instant with reduced motion.
Row {
    id: root
    property string text: ""
    property bool strong: false
    property bool ignoreTextOverride: false
    property color baseColor: Theme.text
    property int pixelSize: Theme.sizeMd
    property var _plan: []
    property string _old: ""
    property string _before: ""
    property int _dir: 1
    signal rolled()

    onTextChanged: {
        const before = _old
        _before = before
        _plan = MT.rollPlan(before, text)
        _dir = MT.rollDirection(before, text)
        _old = text
        rolled()
    }
    Component.onCompleted: { _plan = MT.rollPlan("", text); _old = text }

    Repeater {
        model: root._plan.length
        Item {
            id: cell
            required property int index
            readonly property var c: root._plan[index] || ({ ch: "", roll: false, delay: 0 })
            property string was: ""
            implicitWidth: now.implicitWidth
            implicitHeight: now.implicitHeight
            width: implicitWidth
            height: implicitHeight
            clip: true   // the rolling digit stays inside its cell (rectangular scissor clip; cheap)

            Connections {
                target: root
                function onRolled() {
                    if (!cell.c.roll || Theme.reducedMotion) return
                    roll.stop()
                    cell.was = root._before.charAt(cell.index)
                    roll.start()
                }
            }

            BarLabel {
                id: before
                visible: roll.running
                text: cell.was
                strong: root.strong; ignoreTextOverride: root.ignoreTextOverride; baseColor: root.baseColor
                font.pixelSize: root.pixelSize
                transform: Translate { id: tBefore }
            }
            BarLabel {
                id: now
                text: cell.c.ch
                strong: root.strong; ignoreTextOverride: root.ignoreTextOverride; baseColor: root.baseColor
                font.pixelSize: root.pixelSize
                transform: Translate { id: tNow }
            }
            SequentialAnimation {
                id: roll
                ScriptAction { script: { tBefore.y = 0; tNow.y = root._dir * cell.height } }
                PauseAnimation { duration: Theme.animMs(cell.c.delay) }
                ParallelAnimation {
                    NumberAnimation { target: tBefore; property: "y"; to: -root._dir * cell.height; duration: Theme.animMs(240); easing.type: Easing.InOutCubic }
                    NumberAnimation { target: tNow; property: "y"; to: 0; duration: Theme.animMs(260); easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                }
            }
        }
    }
}
