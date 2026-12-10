pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// TRACE tab as a profiler (herdr-notch TraceView): the finding, a YOU lane, one lane per agent (helpers indented),
// clock axis + signal NOW rule. Hover → laneHovered (160ms dwell, feeds the side card) · click → jump.
Item {
    id: trace

    property string zoom: "1H"
    signal jumped()
    signal laneHovered(string spaceID)

    readonly property int windowSec: zoom === "24H" ? 86400 : zoom === "6H" ? 21600 : 3600
    // build the trace only while the TRACE tab is actually shown; a hidden StackLayout child would
    // otherwise rebuild the whole dataset on every Herdr tick
    readonly property var td: (trace.visible && HerdrService.traceData ? HerdrService.traceData(windowSec, HerdrService.historyRevision) : null)
                                || ({ you: [], lanes: [], ticks: [], hidden: 0, waitedTotal: 0, waitingAgents: 0, recordingSinceText: "" })
    readonly property var lanes: td.lanes || []
    readonly property real labelW: 165
    readonly property real figW: 68
    readonly property real trackX: labelW
    readonly property real trackW: Math.max(40, width - labelW - figW - 8)
    readonly property real lanesH: lanes.reduce((h, l) => h + (l.isChild ? 18 : 24), 0)
    readonly property real naturalHeight: 24 + 22 + 5 + Math.max(lanesH, 40) + (td.hidden > 0 ? 18 : 0) + 18
    property string pendingSpace: ""
    property string hoverSpace: ""            // every lane of the hovered space lights, not just the one under the pointer
    property string tipText: ""
    property point tipAt: Qt.point(0, 0)
    function stateWord(s) { return s === "needs" ? qsTr("needs you") : s === "fault" ? qsTr("error") : s === "working" ? qsTr("working") : s === "done" ? qsTr("done") : qsTr("idle") }
    function showTip(item, text) { const p = item.mapToItem(trace, item.width / 2, 0); tipAt = Qt.point(p.x, p.y); tipText = text }
    function hideTip(text) { if (tipText === text) tipText = "" }

    function inkOf(s) { return s === "needs" ? Theme.signal : s === "fault" ? Theme.warning : s === "working" ? Theme.nominal : Theme.muted }
    function spanX(x0) { return trackX + Math.max(0, x0) * trackW }
    function spanW(x0, x1, min) { return Math.max(min, (Math.min(1, x1) - Math.max(0, x0)) * trackW) }

    Timer { id: dwell; interval: 160; onTriggered: trace.laneHovered(trace.pendingSpace) }
    Item {
        id: finding
        width: parent.width
        height: 24
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7
            Rectangle { visible: trace.td.waitedTotal > 0; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; color: Theme.signal }
            HerdrLabel {
                text: trace.td.waitedTotal > 0 ? qsTr("Agents waited on you for ") + trace.td.waitedTotalText : qsTr("Nothing waited on you in this window.")
                size: "sm"; strong: trace.td.waitedTotal > 0
                color: trace.td.waitedTotal > 0 ? Theme.text : Theme.textSecondary
            }
            HerdrLabel {
                visible: trace.td.waitedTotal > 0
                text: qsTr("across ") + trace.td.waitingAgents + (trace.td.waitingAgents === 1 ? qsTr(" agent") : qsTr(" agents"))
                size: "sm"; strong: false; color: Theme.textSecondary
            }
        }
        HerdrLabel {
            visible: (trace.td.recordingSinceText || "") !== ""
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: qsTr("Recording since ") + trace.td.recordingSinceText
            size: "xs"; strong: false; color: Theme.muted
        }
    }

    Item {
        id: grid
        anchors { top: finding.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }

        // tick grid + NOW rule behind every lane
        Repeater {
            model: trace.td.ticks || []
            delegate: Rectangle {
                required property var modelData
                x: Math.round(trace.trackX + modelData.frac * trace.trackW)
                width: 1; height: grid.height - axis.height
                color: Theme.hairline
            }
        }
        Rectangle { x: Math.round(trace.trackX + trace.trackW) - 1; width: 1; height: grid.height - 4; color: Theme.signal }

        // YOU lane
        Item {
            id: youLane
            width: parent.width
            height: 22
            HerdrLabel { anchors.verticalCenter: parent.verticalCenter; text: qsTr("YOU"); size: "sm" }
            Rectangle { x: trace.trackX; width: trace.trackW; height: 10; anchors.verticalCenter: parent.verticalCenter; color: Theme.elevated; opacity: 0.6 }
            Repeater {
                model: trace.td.you || []
                delegate: Rectangle {
                    id: youBar
                    required property var modelData
                    x: trace.spanX(modelData.x0)
                    width: trace.spanW(modelData.x0, modelData.x1, 2)
                    height: 10
                    y: 6
                    color: Theme.text
                    readonly property string tip: qsTr("You: ") + (modelData.space || "") + ", " + (modelData.when || "")
                    HoverHandler { onHoveredChanged: hovered ? trace.showTip(youBar, youBar.tip) : trace.hideTip(youBar.tip) }
                    HerdrLabel {
                        visible: youBar.width > 40
                        anchors { fill: parent; leftMargin: Theme.spaceXs; rightMargin: Theme.spaceXs }
                        text: youBar.modelData.space || ""
                        size: "xs"; color: Theme.base
                    }
                }
            }
        }
        Rectangle { id: youRule; y: youLane.height + 2; width: parent.width; height: 1; color: Theme.hairline }

        Flickable {
            id: flick
            y: youRule.y + 3
            width: parent.width
            height: grid.height - y - axis.height
            contentHeight: laneCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: laneCol
                width: flick.width
                Repeater {
                    model: trace.lanes
                    delegate: Item {
                        id: lane
                        required property var modelData
                        readonly property var meta: modelData.meta || ({})
                        readonly property bool child: !!modelData.isChild
                        readonly property real barH: child ? 6 : 10
                        readonly property real indent: child ? 14 : 0
                        readonly property string spaceID: String(meta.spaceID || meta.spaceId || "")
                        width: laneCol.width
                        height: child ? 18 : 24

                        Rectangle { anchors.fill: parent; color: laneHover.hovered || (lane.spaceID !== "" && trace.hoverSpace === lane.spaceID) ? Theme.surface : "transparent" }
                        Component.onDestruction: if (laneHover.hovered) { trace.hoverSpace = ""; trace.tipText = "" }
                        Row {
                            x: lane.indent
                            width: trace.labelW - lane.indent - 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            clip: true
                            HerdrLabel {
                                id: spaceLabel
                                visible: !lane.child
                                text: lane.meta.space || lane.meta.workspaceName || ""
                                size: "sm"; elide: Text.ElideNone
                            }
                            HerdrLabel {
                                width: parent.width - (spaceLabel.visible ? spaceLabel.implicitWidth : 0)
                                text: lane.child ? (lane.meta.title || qsTr("helper")) : (lane.meta.title ? "  " + lane.meta.title : "")
                                size: "xs"; strong: false
                                color: lane.child ? Theme.muted : Theme.textSecondary
                            }
                        }
                        Repeater {
                            model: lane.modelData.segments || []
                            delegate: Rectangle {
                                id: seg
                                required property var modelData
                                readonly property bool trail: modelData.state === "done"
                                readonly property string tip: (lane.meta.space || lane.meta.title || "") + ": " + trace.stateWord(modelData.state) + ", " + (modelData.when || "")
                                HoverHandler { id: segHover; margin: 3; onHoveredChanged: hovered ? trace.showTip(seg, seg.tip) : trace.hideTip(seg.tip) }
                                Component.onDestruction: if (segHover.hovered) trace.hideTip(seg.tip)
                                visible: modelData.state !== "idle"
                                x: trace.spanX(modelData.x0)
                                width: trace.spanW(modelData.x0, modelData.x1, 2)
                                height: trail ? 2 : lane.barH
                                y: Math.round((lane.height - height) / 2)
                                color: trace.inkOf(modelData.state)
                                opacity: modelData.state === "working" ? 0.8 : trail ? 0.7 : 1
                            }
                        }
                        Repeater {   // where your attention overlapped this agent
                            model: lane.modelData.yours || []
                            delegate: Rectangle {
                                required property var modelData
                                x: trace.spanX(modelData.x0)
                                width: trace.spanW(modelData.x0, modelData.x1, 2)
                                height: 1.5
                                y: Math.round(lane.height / 2 + lane.barH / 2 + 2)
                                color: Theme.text
                            }
                        }
                        HerdrLabel {
                            id: fig
                            readonly property string tip: lane.modelData.waited >= 60 && lane.modelData.unattended >= 60
                                ? qsTr("%1 of that unattended").arg(lane.modelData.unattendedText) : ""
                            HoverHandler { enabled: fig.tip !== ""; onHoveredChanged: hovered ? trace.showTip(fig, fig.tip) : trace.hideTip(fig.tip) }
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            width: trace.figW
                            horizontalAlignment: Text.AlignRight
                            text: lane.modelData.waited >= 60 ? qsTr("waited ") + lane.modelData.waitedText
                                : lane.modelData.ran >= 60 && !lane.child ? qsTr("ran ") + lane.modelData.ranText : ""
                            size: "xs"; strong: false
                            color: lane.modelData.waited >= 60 ? Theme.signalInk : Theme.muted
                        }
                        HoverHandler {
                            id: laneHover
                            cursorShape: Qt.PointingHandCursor
                            onHoveredChanged: {
                                if (hovered) { trace.pendingSpace = lane.spaceID; trace.hoverSpace = lane.spaceID; dwell.restart() }
                                else {
                                    if (trace.pendingSpace === lane.spaceID) dwell.stop()
                                    if (trace.hoverSpace === lane.spaceID) trace.hoverSpace = ""
                                }
                            }
                        }
                        PanelAction {
                            anchors.fill: parent
                            label: (lane.meta.space || "") + ", " + qsTr("waited ") + (lane.modelData.waitedText || "0s")
                            onActivated: {
                                HerdrService.jumpToAgent(lane.meta.rawSpaceId || lane.spaceID, lane.modelData.id)
                                trace.jumped()
                            }
                        }
                    }
                }
                HerdrLabel {
                    visible: trace.td.hidden > 0
                    height: 18
                    text: qsTr("and %1 quieter agents").arg(trace.td.hidden)
                    size: "xs"; strong: false; color: Theme.muted
                }
                HerdrLabel {
                    visible: trace.lanes.length === 0
                    width: laneCol.width
                    height: 40
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Nothing ran in this window. Agents appear here as they work.")
                    size: "sm"; strong: false; color: Theme.textSecondary
                }
            }
        }

        // axis: clock ticks + now
        Item {
            id: axis
            anchors.bottom: parent.bottom
            width: parent.width
            height: 18
            Repeater {
                model: trace.td.ticks || []
                delegate: HerdrLabel {
                    required property var modelData
                    x: Math.round(trace.trackX + modelData.frac * trace.trackW) + 3
                    height: axis.height
                    text: modelData.label
                    size: "xs"; strong: false; color: Theme.muted
                }
            }
            HerdrLabel {
                x: Math.round(trace.trackX + trace.trackW) + 4
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("now")
                size: "xs"; color: Theme.signalInk
            }
        }
    }

    Rectangle {   // one shared hover tooltip for spans, YOU spans and the unattended figure
        visible: trace.tipText !== ""
        z: 100
        width: tipLabel.implicitWidth + 12; height: tipLabel.implicitHeight + 6
        x: Math.round(Math.max(0, Math.min(trace.width - width, trace.tipAt.x - width / 2)))
        y: Math.round(trace.tipAt.y - height - 4 < 0 ? trace.tipAt.y + 16 : trace.tipAt.y - height - 4)
        color: Theme.elevated
        border { width: 1; color: Theme.hairline }
        HerdrLabel { id: tipLabel; anchors.centerIn: parent; text: trace.tipText; size: "xs"; strong: false; color: Theme.text }
    }
}
