pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import qs.services
import qs.components
import "HerdrGeom.js" as Geom
import "../../services/herdr/HerdrDecision.js" as Decision

// What is going on inside one workspace (herdr-notch DetailCard): header, every agent in it (hover one to read
// its screen, click to jump), the latest readable lines from the active agent (live `hc read` tail, 2s poll
// while visible), and a JUMP action. Content only — the drawer draws the frame (side card) or embeds it (split).
Item {
    id: card

    required property var workspace
    property bool embedded: false
    property string hoveredAgentAddr: ""

    readonly property string workspaceId: workspace ? String(workspace.id) : ""
    readonly property var agents: workspace ? (workspace.agents || []) : []
    readonly property var activeAgent: {
        if (!workspace) return null
        for (const a of agents) if (a.address === hoveredAgentAddr) return a
        return workspace.top || null
    }
    readonly property string activeAddr: activeAgent ? String(activeAgent.address) : ""
    readonly property string cwdShort: {
        const c = (workspace && (workspace.cwd || (workspace.top && workspace.top.cwd))) || ""
        const home = Quickshell.env("HOME") || ""
        return home !== "" && c.indexOf(home) === 0 ? "~" + c.slice(home.length) : c
    }
    readonly property bool tailReady: HerdrService.tailAddress === activeAddr && !HerdrService.tailLoading
    readonly property var paragraphs: tailReady ? (HerdrService.tailParagraphs || []).slice(-2) : []
    readonly property var decision: Decision.extractPending(paragraphs, activeAgent ? activeAgent.state : "")

    function inkOf(s) { return s === "needs" ? Theme.signal : s === "fault" ? Theme.warning : s === "working" ? Theme.nominal : Theme.muted }
    function agentRight(a) {
        return a.state === "needs" ? qsTr("needs you") : a.state === "fault" ? "[!] " + qsTr("error")
             : a.state === "working" ? qsTr("working") : (a.ageText || "")
    }
    function refresh() { if (activeAddr !== "" && card.visible) HerdrService.requestTail(activeAddr) }
    function jump(a) {
        if (!a) return
        HerdrService.jumpToAgent(a.address, false)
    }

    implicitWidth: 310
    implicitHeight: col.implicitHeight
    Accessible.role: Accessible.Pane
    Accessible.name: workspace ? workspace.name : ""

    onWorkspaceIdChanged: hoveredAgentAddr = ""
    onActiveAddrChanged: refresh()
    onVisibleChanged: refresh()
    Component.onCompleted: refresh()
    Timer { interval: 2000; repeat: true; running: card.visible && card.activeAddr !== ""; onTriggered: card.refresh() }

    ColumnLayout {
        id: col
        anchors.fill: parent
        spacing: 0

        ColumnLayout {   // 1. header
            Layout.fillWidth: true
            Layout.margins: 10
            spacing: 3
            HerdrLabel { Layout.fillWidth: true; text: card.workspace ? card.workspace.name : ""; size: "md" }
            HerdrLabel {
                Layout.fillWidth: true
                text: card.workspace ? (card.workspace.machineName || card.workspace.machine || "") + (card.cwdShort ? "  ·  " + card.cwdShort : "") : ""
                size: "xs"; strong: false; color: Theme.textSecondary
                elide: Text.ElideMiddle
            }
            HerdrLabel {
                Layout.fillWidth: true
                Layout.topMargin: 3
                visible: text !== ""
                text: card.workspace ? (card.workspace.summary || "") : ""
                size: "sm"; strong: false; color: Theme.text
                wrapMode: Text.Wrap; maximumLineCount: 2
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

        ColumnLayout {   // 2. every agent
            Layout.fillWidth: true
            Layout.topMargin: 4; Layout.bottomMargin: 4
            spacing: 0
            Repeater {
                model: card.agents.slice(0, 5)
                delegate: Item {
                    id: line
                    required property var modelData
                    readonly property bool child: !!modelData.isChild
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    Rectangle { anchors { fill: parent; leftMargin: 4; rightMargin: 4 } color: lineHover.hovered ? Theme.elevated : "transparent" }
                    HerdrMark {
                        id: dot
                        x: line.child ? 24 : 12
                        anchors.verticalCenter: parent.verticalCenter
                        size: line.child ? 4 : 6
                        status: line.modelData.state || "idle"
                        ink: card.inkOf(line.modelData.state)
                    }
                    HerdrLabel {
                        id: app
                        anchors { left: dot.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                        text: line.modelData.appName || line.modelData.app || ""
                        size: line.child ? "xs" : "sm"
                        color: line.child ? Theme.textSecondary : Theme.text
                        elide: Text.ElideNone
                    }
                    HerdrLabel {
                        anchors { left: app.right; leftMargin: 7; right: stateText.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: line.modelData.title || ""
                        size: "xs"; strong: false; color: Theme.textSecondary
                    }
                    HerdrLabel {
                        id: stateText
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: card.agentRight(line.modelData)
                        size: "xs"; elide: Text.ElideNone
                        color: line.modelData.state === "needs" ? Theme.signal : line.modelData.state === "fault" ? Theme.warning : Theme.muted
                    }
                    HoverHandler {
                        id: lineHover
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: {
                            if (hovered) { card.hoveredAgentAddr = line.modelData.address; HerdrService.requestTail(line.modelData.address) }
                            else if (card.hoveredAgentAddr === line.modelData.address) card.hoveredAgentAddr = ""
                        }
                    }
                    PanelAction { anchors.fill: parent; label: (line.modelData.appName || "") + ", " + card.agentRight(line.modelData); onActivated: card.jump(line.modelData) }
                }
            }
            HerdrLabel {
                visible: card.agents.length > 5
                Layout.leftMargin: 12
                Layout.preferredHeight: 20
                text: qsTr("and %1 more").arg(card.agents.length - 5)
                size: "xs"; strong: false; color: Theme.muted
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }

        ColumnLayout {   // 3. terminal readout
            Layout.fillWidth: true
            Layout.fillHeight: card.embedded
            Layout.margins: 10
            spacing: 7
            HerdrLabel {
                Layout.fillWidth: true
                text: qsTr("LATEST FROM ") + String(card.activeAgent ? (card.activeAgent.appName || card.activeAgent.app || "") : "").toUpperCase()
                size: "xs"; color: Theme.muted
            }
            Column {   // skeleton while the screen is read, same rhythm as the text that replaces it
                id: skeleton
                visible: !card.tailReady
                Layout.fillWidth: true
                spacing: 7
                Repeater {
                    model: [0.92, 0.7, 0.84, 0.46]
                    delegate: Rectangle {
                        required property real modelData
                        width: skeleton.width * modelData; height: 5
                        color: Theme.elevated
                    }
                }
                SequentialAnimation on opacity {
                    running: skeleton.visible && !Theme.reducedMotion
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: Theme.animMs(800); easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: Theme.animMs(800); easing.type: Easing.InOutSine }
                }
            }
            HerdrLabel {
                visible: card.tailReady && card.paragraphs.length === 0
                Layout.fillWidth: true
                text: qsTr("Nothing readable on its screen yet.")
                size: "sm"; strong: false; color: Theme.textSecondary
            }
            Repeater {
                model: card.paragraphs
                delegate: HerdrLabel {
                    required property string modelData
                    required property int index
                    readonly property bool newest: index === card.paragraphs.length - 1
                    Layout.fillWidth: true
                    text: modelData
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    lineHeight: 1.35
                    maximumLineCount: newest ? (card.embedded ? 8 : 6) : 3
                    size: "sm"; strong: false
                    color: newest ? Theme.text : Theme.textSecondary
                }
            }
            Rectangle {
                visible: card.decision.pending
                Layout.fillWidth: true
                implicitHeight: decCol.implicitHeight + 12
                radius: 3
                color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.08)
                border.width: 1; border.color: Theme.signal
                ColumnLayout {
                    id: decCol
                    anchors { fill: parent; margins: 6 }
                    spacing: 4
                    HerdrLabel { text: qsTr("PENDING DECISION"); size: "xs"; color: Theme.signal }
                    HerdrLabel { Layout.fillWidth: true; text: card.decision.prompt; size: "xs"; strong: false; color: Theme.text; wrapMode: Text.Wrap; maximumLineCount: 2 }
                }
            }
            Item { visible: card.embedded; Layout.fillHeight: true }
        }

        RowLayout {   // 4. action strip
            Layout.fillWidth: true
            Layout.leftMargin: 10; Layout.rightMargin: 10; Layout.bottomMargin: 10
            spacing: 8
            Item {
                Layout.preferredWidth: jumpLabel.implicitWidth + 18
                Layout.preferredHeight: 18
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: jumpHover.hovered ? Theme.elevated : "transparent"
                        strokeColor: Theme.signal
                        strokeWidth: 1
                        PathSvg { path: Geom.panel(0.5, 0.5, jumpLabel.implicitWidth + 17, 17, 4) }
                    }
                }
                HerdrLabel { id: jumpLabel; anchors.centerIn: parent; text: qsTr("JUMP ↗"); size: "xs"; color: Theme.signal }
                HoverHandler { id: jumpHover; cursorShape: Qt.PointingHandCursor }
                PanelAction { anchors.fill: parent; label: qsTr("Jump to agent"); onActivated: card.jump(card.activeAgent) }
            }
            Item {
                visible: card.activeAgent && card.activeAgent.state === "needs"
                Layout.preferredWidth: ackLabel.implicitWidth + 14
                Layout.preferredHeight: 18
                Rectangle { anchors.fill: parent; radius: 3; color: ackHover.hovered ? Theme.elevated : "transparent"; border.width: 1; border.color: Theme.hairline }
                HerdrLabel { id: ackLabel; anchors.centerIn: parent; text: qsTr("ACK"); size: "xs"; color: Theme.textSecondary }
                HoverHandler { id: ackHover; cursorShape: Qt.PointingHandCursor }
                PanelAction { anchors.fill: parent; label: qsTr("Acknowledge agent"); onActivated: if (card.activeAddr) HerdrService.acknowledge(card.activeAddr) }
            }
            Item { Layout.fillWidth: true }
            HerdrLabel { text: qsTr("↵ JUMP"); size: "xs"; color: Theme.textSecondary }
        }
    }
}
