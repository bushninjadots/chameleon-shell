pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.widgets.herdr
import "RoomMath.js" as RM

// RoomFoot — the one line at the foot of the dark room: what the window under the pointer is, what letting go will do, or
// which agent waits for you, with its pulse. With nothing to say: what the whole computer is doing.
Item {
    id: foot
    required property var ov                    // RoomOverview
    readonly property var win: ov.wins[ov.nearAddr || ov.hoverAddr || ov.pickAddr] || null
    readonly property var target: ov.wsList.find(w => w.id === ov.dropWs) || null
    readonly property bool agent: ov.asks !== null && !ov.heldAddr && !win && !ov.searching
    readonly property string words: {
        if (ov.heldAddr) {
            const mode = ov.dropMode, on = ov.wins[ov.dropOn], name = on ? on.title.length > 40 ? on.title.slice(0, 39) + "…" : on.title : qsTr("its other tabs")
            if (!target) return ov.tiling ? qsTr("Carry it to a side of a window, onto its middle to join them as tabs, or into the open") : qsTr("Carry it to a workspace, or let go in the open for a new one")
            if (target.isNew) return qsTr("Let go: a new workspace")
            if (mode === "float") return qsTr("Let go: floating on workspace %1").arg(target.id)
            if (ov.dropOn) return (mode === "tab" ? qsTr("Let go: a tab with %1") : mode === "left" ? qsTr("Let go: left of %1") : mode === "right" ? qsTr("Let go: right of %1")
                                 : mode === "up" ? qsTr("Let go: above %1") : qsTr("Let go: below %1")).arg(name) + "     " + qsTr("Shift floats it")
            if (ov.tiling) return qsTr("Let go: workspace %1     Shift floats it").arg(target.id)
            return (mode === "stack" ? qsTr("Let go: workspace %1, stacked with its windows") : qsTr("Let go: workspace %1, beside its windows")).arg(target.id) + "     " + qsTr("Shift floats it, Ctrl stacks it")
        }
        if (win && ov.nearAddr) return win.title + "     " + qsTr("Enter opens it, Space puts it back, arrows show the next")
        if (win) return win.title + "     " + (cost ? cost + "     " : "") + (win.tabs.length ? qsTr("1 of %1 tabs, drag it out to part them").arg(win.tabs.length + 1) : qsTr("Space looks closer"))
        if (agent) return qsTr("%1 needs you").arg(ov.asks.app) + (ov.asks.text ? ":  " + ov.asks.text : "")
        return ov.searching ? "" : ov.costs.machine
    }
    readonly property string cost: win ? ov.costs.say(win) : ""
    readonly property bool resting: !win && !agent && !ov.heldAddr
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
            color: foot.resting ? Theme.muted : Theme.text
            font { family: Theme.fontDisplay; pixelSize: Theme.sizeLg }
        }
    }
}
