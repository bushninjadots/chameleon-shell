pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// The last hour in the space of a counter (herdr-notch MiniTrace): the four lanes that matter most as 2px
// hairline tracks. needs = signal, fault = warning, working = nominal; done/idle leave the track bare.
// All four tracks always render so the module width (38px) never moves.
Column {
    id: root

    property var lanes: HerdrService.miniTraceLanes || []
    readonly property int laneCount: 4
    readonly property real trackW: 38

    function inkOf(s) { return s === "needs" ? Theme.signal : s === "fault" ? Theme.warning : Theme.nominal }

    spacing: Theme.spaceXxs
    Accessible.role: Accessible.Chart
    Accessible.name: qsTr("Agent activity over the last hour")

    Repeater {
        model: root.laneCount
        delegate: Item {
            id: lane
            required property int index
            readonly property var entry: index < root.lanes.length ? root.lanes[index] : null
            width: root.trackW
            height: 2
            clip: true

            Rectangle { anchors.fill: parent; color: Theme.elevated; opacity: 0.7 }
            Repeater {
                model: lane.entry ? (lane.entry.segments || []) : []
                delegate: Rectangle {
                    required property var modelData
                    readonly property string st: modelData.state
                    visible: st === "needs" || st === "fault" || st === "working"
                    x: Math.round(Math.max(0, modelData.x0) * lane.width)
                    width: Math.min(lane.width - x, Math.max(2, Math.round((modelData.x1 - modelData.x0) * lane.width)))
                    height: 2
                    color: root.inkOf(st)
                }
            }
        }
    }
}
