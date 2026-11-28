pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// View 02 // TRACE: YOU lane on top (Herdr focus, sampled only while Herdr is the front window), then agent lanes
// sorted by total needs-you time, helpers indented under their parent. signal = needs you · nominal = working ·
// thin muted = finished · warning = error · 1.5px text underline = you were watching that agent. Click → jump.
Item {
    id: trace
    property string zoom: "1H"
    signal jumped()

    readonly property real windowMs: zoom === "24H" ? 86400000 : zoom === "6H" ? 21600000 : 3600000
    readonly property var traceData: HerdrService.traceLanes(windowMs, HerdrService.historyRevision)
    readonly property var lanes: traceData.lanes.slice(0, 8)
    readonly property real labelW: 44
    readonly property real trackW: width - labelW
    readonly property var ticks: zoom === "24H" ? ["-24h", "-18h", "-12h", "-6h", "NOW"]
                               : zoom === "6H" ? ["-6h", "-4.5h", "-3h", "-1.5h", "NOW"] : ["-60m", "-45m", "-30m", "-15m", "NOW"]

    function spaceOf(address) {
        for (const w of HerdrService.workspaces) for (const a of w.agents) if (a.address === address) return w.id
        return ""
    }
    function colorOf(s) { return s === "needs" ? Theme.signal : s === "fault" ? Theme.warning : s === "working" ? Theme.nominal : Theme.muted }

    Column {
        id: lanesCol
        width: parent.width
        spacing: 4
        // YOU
        Item {
            id: youLane
            width: parent.width; height: 12
            HerdrLabel { text: qsTr("YOU"); size: "xs"; anchors.verticalCenter: parent.verticalCenter }
            Rectangle { x: trace.labelW; width: trace.trackW; height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline }
            Repeater {
                model: trace.traceData.you
                delegate: Rectangle {
                    required property var modelData
                    x: trace.labelW + modelData.x0 * trace.trackW
                    width: Math.max(1, (modelData.x1 - modelData.x0) * trace.trackW)
                    height: 4; y: (youLane.height - height) / 2
                    color: Theme.text
                }
            }
        }
        Repeater {
            model: trace.lanes
            delegate: Item {
                id: lane
                required property var modelData
                readonly property bool helper: modelData.depth > 0
                width: parent.width; height: helper ? 12 : 16
                HerdrLabel {
                    x: lane.helper ? 5 : 0
                    width: trace.labelW - x - 2
                    text: (lane.helper ? "└ " : "") + lane.modelData.address
                    size: "xs"; color: Theme.muted
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle { x: trace.labelW; width: trace.trackW; height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.hairline; opacity: 0.5 }
                Repeater {
                    model: lane.modelData.segments
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool fin: modelData.state === "done" || modelData.state === "idle"
                        x: trace.labelW + modelData.x0 * trace.trackW + (lane.helper ? 5 : 0)
                        width: Math.max(1, (modelData.x1 - modelData.x0) * trace.trackW - (lane.helper ? 5 : 0))
                        height: fin ? 2 : (lane.helper ? 4 : 7)
                        y: (lane.height - height) / 2
                        color: trace.colorOf(modelData.state)
                    }
                }
                Repeater {
                    model: lane.modelData.watched
                    delegate: Rectangle {
                        required property var modelData
                        x: trace.labelW + modelData.x0 * trace.trackW
                        width: Math.max(1, (modelData.x1 - modelData.x0) * trace.trackW)
                        height: 1.5; y: lane.height / 2 + 4
                        color: Theme.text
                    }
                }
                TapHandler {
                    onTapped: { HerdrService.jumpToAgent(trace.spaceOf(lane.modelData.address), lane.modelData.address); trace.jumped() }
                }
            }
        }
        Item {
            width: parent.width; height: 12
            Repeater {
                model: trace.ticks
                delegate: HerdrLabel {
                    required property string modelData
                    required property int index
                    x: trace.labelW + index * trace.trackW / 4 - (index === 4 ? implicitWidth : index === 0 ? 0 : implicitWidth / 2)
                    text: modelData; size: "xs"
                    color: index === 4 ? Theme.signal : Theme.muted
                }
            }
        }
    }
    Rectangle { x: trace.labelW + trace.trackW - 1; width: 1; height: lanesCol.height - 12; color: Theme.signal }
    HerdrLabel {
        visible: trace.lanes.length === 0
        anchors.centerIn: parent
        text: qsTr("No agent history yet. Lanes fill in as agents work.")
        size: "sm"; strong: false; color: Theme.muted
    }
}
