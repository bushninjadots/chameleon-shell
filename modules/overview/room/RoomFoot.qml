pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.widgets.herdr
import "RoomMath.js" as RM

// RoomFoot — the one line at the foot of the dark room: what the window under the pointer is, what letting go will do, or
// which agent waits for you, with its pulse.
Item {
    id: foot
    required property var ov                    // RoomOverview
    readonly property var win: ov.wins[ov.hoverAddr || ov.pickAddr] || null
    readonly property var target: ov.wsList.find(w => w.id === ov.dropWs) || null
    readonly property bool agent: ov.asks !== null && !ov.heldAddr && !win && !ov.searching
    readonly property string words: {
        if (ov.heldAddr) {
            const how = ov.dropMode === "float" ? qsTr("floating") : ov.dropMode === "stack" ? qsTr("stacked with its windows") : qsTr("beside its windows")
            if (!target) return qsTr("Carry it to a workspace, or let go in the open for a new one")
            return target.isNew ? qsTr("Let go: a new workspace") : qsTr("Let go: workspace %1, %2     Shift floats it, Ctrl stacks it").arg(target.id).arg(how)
        }
        if (win) return win.title
        if (agent) return qsTr("%1 needs you").arg(ov.asks.app) + (ov.asks.text ? ":  " + ov.asks.text : "")
        return ""
    }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: foot.ov.hole.y1 - height - 24
        spacing: 12
        opacity: foot.words !== "" && !foot.ov.searching ? RM.clamp(1 - 2.4 * foot.ov.motion.n, 0, 1) : 0
        visible: opacity > 0.01
        HeartTrace {
            anchors.verticalCenter: parent.verticalCenter
            visible: foot.agent
            width: 110; height: 26
            beat: "needs"; address: foot.ov.asks ? foot.ov.asks.addr : ""; ink: Theme.signal
        }
        Text {
            text: foot.words
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, foot.width * 0.6); elide: Text.ElideRight
            color: Theme.text
            font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg }
        }
    }
}
