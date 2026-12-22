pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// One workspace row (38px, herdr-notch Row): 2px state accent · status mark · name over what its top agent is
// doing · agent dots (when >1 agent) · age. Hover → hovered(ws), click → activated(ws).
Item {
    id: row

    required property var workspace
    property bool selected: false
    property bool compact: false
    property bool glide: false            // the list draws a gliding selection behind it
    signal hovered(var ws)
    signal activated(var ws)

    readonly property var lead: workspace.top || ({})
    readonly property var agents: workspace.agents || []
    readonly property string st: workspace.state || lead.state || "idle"
    readonly property color accent: inkOf(st)
    readonly property string stateLabel: st === "needs" ? qsTr("needs you") : st === "fault" ? qsTr("error")
                                       : st === "working" ? qsTr("working") : st === "done" ? qsTr("done") : qsTr("idle")
    readonly property bool quiet: st === "done" || st === "idle"

    function inkOf(s) { return s === "needs" ? Theme.signal : s === "fault" ? Theme.warning : s === "working" ? Theme.nominal : Theme.muted }

    implicitHeight: compact ? 22 : 38
    Accessible.role: Accessible.ListItem
    Accessible.name: qsTr("%1, %2").arg(workspace.name).arg(stateLabel)

    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(6)
        color: row.selected ? (row.glide ? "transparent" : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
             : rowHover.hovered ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.45) : "transparent"
    }
    InkPointerReaction { z: 0; radius: Theme.corner(6); selected: row.selected; showRail: false }
    Rectangle {   // state accent
        x: 2; y: Math.round(parent.height * 0.2); width: 2; height: Math.round(parent.height * 0.6); radius: 1
        color: row.accent
        opacity: row.quiet && !row.selected ? 0.5 : 1
    }
    HerdrMark {   // status mark: square = needs/fault (needs breathes), turning ring = working, dot = done/idle
        id: mark
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        size: 7
        status: row.st
        ink: row.accent
    }

    Column {
        anchors { left: mark.right; leftMargin: 10; right: side.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 2
        HerdrLabel {
            width: parent.width
            text: row.compact && row.lead.address ? (row.workspace.name || "") + " · " + row.lead.address : row.workspace.name || ""
            size: "sm"
            color: row.quiet ? Theme.textSecondary : Theme.text
        }
        HerdrLabel {
            width: parent.width
            visible: !row.compact
            text: row.lead.title || ((row.lead.appName || row.lead.app || "") + " · " + row.stateLabel)
            size: "xs"
            strong: false
            color: Theme.textSecondary
        }
    }

    Row {
        id: side
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 8
        Row {   // agent dots: parents 5.5px, helpers 4px
            visible: row.agents.length > 1
            height: 6; anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Repeater {
                model: row.agents.slice(0, 5)
                delegate: Rectangle {
                    required property var modelData
                    readonly property real d: modelData.isChild ? 4 : 5.5
                    y: (6 - d) / 2
                    width: d; height: d; radius: d / 2
                    color: row.inkOf(modelData.state)
                }
            }
            HerdrLabel {
                visible: row.agents.length > 5
                anchors.verticalCenter: parent.verticalCenter
                text: "+" + (row.agents.length - 5)
                size: "xs"; color: Theme.muted
            }
        }
        HerdrLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: row.st === "needs" || row.st === "fault" ? HerdrService.fmtWait(row.lead.waitS || 0) : row.lead.ageText || ""
            size: "xs"
            horizontalAlignment: Text.AlignRight
            color: row.st === "needs" ? Theme.signal : Theme.muted
        }
    }

    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) row.hovered(row.workspace) }
    PanelAction { anchors.fill: parent; label: qsTr("Open workspace"); onActivated: row.activated(row.workspace) }
}
