pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "ApartMath.js" as AM

// ApartThread — every change, as knots on a thread. Pull the ring back to undo, forward to have it again; it lets go as you do.
Item {
    id: root
    readonly property var data_: AM.thread(ShellState.edits.undoStack, ShellState.edits.redoStack, 24)
    readonly property int count: data_.list.length
    readonly property int now: data_.now
    property int held: -1                    // the knot under your hand
    property int wanted: -1                  // where to go once the settings are saved
    readonly property int shown: held >= 0 ? held : wanted >= 0 ? wanted : now
    property string trouble: ""              // why a step back or forward did nothing
    readonly property string label: trouble !== "" ? trouble : shown > 0 && data_.list[shown - 1] ? data_.list[shown - 1].label : count ? qsTr("As it was before these") : qsTr("As it is")
    implicitHeight: Math.max(28, say.implicitHeight + 8)
    function go(to) { if (count === 0) return; trouble = ""; wanted = Math.max(0, Math.min(count, to)); step.start() }
    Timer {
        id: step
        property int tries: 0
        interval: 40; repeat: true
        onTriggered: {
            if (ShellState.pendingWrites && ++tries < 100) return
            tries = 0; stop()
            const n = root.wanted < 0 ? 0 : AM.steps(root.data_, Math.min(root.wanted, root.count))
            const was = root.now
            if (n !== 0) ShellState.stepHistory(n < 0, Math.abs(n))
            if (n !== 0 && root.now === was) { root.trouble = ShellState.pendingWrites ? qsTr("Still saving. Try again") : qsTr("Changed elsewhere since: left as it is"); calm.restart() }
            root.wanted = -1
        }
    }
    Timer { id: calm; interval: 5000; onTriggered: root.trouble = "" }
    activeFocusOnTab: count > 0
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Every change")
    Accessible.description: label
    Accessible.onIncreaseAction: go(now + 1)
    Accessible.onDecreaseAction: go(now - 1)
    Keys.onLeftPressed: go(shown - 1)
    Keys.onRightPressed: go(shown + 1)

    Text {
        textFormat: Text.PlainText
        id: say
        anchors.verticalCenter: parent.verticalCenter
        text: root.count ? qsTr("Pull back to undo") : qsTr("Every change lands on this thread")
        color: Theme.textSecondary
        font { family: Theme.font; pixelSize: Theme.sizeText }
    }
    Text {
        textFormat: Text.PlainText
        id: what
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, root.width * 0.3)
        elide: Text.ElideRight
        text: root.label
        color: Theme.text
        font { family: Theme.font; pixelSize: Theme.sizeText }
    }
    Item {
        id: line
        anchors { left: say.right; right: what.left; leftMargin: 20; rightMargin: 20; top: parent.top; bottom: parent.bottom }
        readonly property real run: width - 16
        function xOf(i) { return 8 + (root.count ? i / root.count * run : 0) }
        Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: line.run; height: 2; radius: 1; color: Qt.alpha(Theme.text, 0.22) }
        Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: line.xOf(root.shown) - 8; height: 2; radius: 1; color: Theme.signal }
        Repeater {
            model: root.count ? root.count + 1 : 0
            Rectangle {
                required property int index
                x: line.xOf(index) - width / 2; anchors.verticalCenter: parent.verticalCenter
                width: 6; height: 6; radius: width / 2
                color: index <= root.shown ? Theme.signal : Theme.textSecondary
            }
        }
        Rectangle {
            x: line.xOf(root.shown) - width / 2; anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; radius: width / 2
            color: Theme.base
            border.width: 2; border.color: root.count ? Theme.signal : Theme.textSecondary
            scale: pull.pressed ? 1.25 : 1
            Behavior on scale { NumberAnimation { duration: Theme.animMs(120) } }
            Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: width / 2; color: root.count ? Theme.signal : Theme.textSecondary }
        }
        MouseArea {
            id: pull
            anchors.fill: parent
            enabled: root.count > 0
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            Accessible.ignored: true
            function at(mx) { return Math.max(0, Math.min(root.count, Math.round((mx - 8) / Math.max(1, line.run) * root.count))) }
            onPressed: e => root.held = at(e.x)
            onPositionChanged: e => { if (pressed) root.held = at(e.x) }
            onReleased: { const to = root.held; root.held = -1; root.go(to) }
            onCanceled: root.held = -1
        }
    }
    Rectangle { anchors { fill: parent; leftMargin: -8; rightMargin: -8 } visible: root.activeFocus; color: "transparent"; radius: Theme.corner(4); border.width: 1; border.color: Theme.signal }
}
