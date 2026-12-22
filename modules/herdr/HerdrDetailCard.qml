pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import qs.services
import qs.components
import "HerdrGeom.js" as Geom
import "../../services/herdr/HerdrDecision.js" as Decision
import "../../services/herdr" as HerdrReply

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

    HerdrReply.HerdrSender {
        id: sender
        onSent: { replyInput.text = ""; card.refresh() }
    }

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
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }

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
                    Rectangle { anchors { fill: parent; leftMargin: 4; rightMargin: 4 } radius: Theme.corner(5); color: lineHover.hovered ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.65) : "transparent" }
                    InkPointerReaction { z: 0; radius: Theme.corner(5); showRail: false }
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
                        anchors { left: app.right; leftMargin: 6; right: stateText.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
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
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }

        ColumnLayout {   // 3. terminal readout
            Layout.fillWidth: true
            Layout.fillHeight: card.embedded
            Layout.margins: 10
            spacing: 6
            HerdrLabel {
                Layout.fillWidth: true
                text: qsTr("LATEST FROM ") + String(card.activeAgent ? (card.activeAgent.appName || card.activeAgent.app || "") : "").toUpperCase()
                size: "xs"; color: Theme.muted
            }
            Column {   // skeleton while the screen is read, same rhythm as the text that replaces it
                id: skeleton
                visible: !card.tailReady
                Layout.fillWidth: true
                spacing: 6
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
                radius: Theme.corner(6)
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

        ColumnLayout {   // 3b. quick reply
            visible: card.activeAddr !== "" && !HerdrService.demo
            Layout.fillWidth: true
            Layout.leftMargin: 10; Layout.rightMargin: 10; Layout.bottomMargin: 6
            spacing: 4
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 24; radius: Theme.corner(6)
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
                    border.width: 1
                    border.color: replyInput.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                    TextInput {
                        id: replyInput
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                        font { family: Theme.font; pixelSize: Theme.sizeSm }
                        Accessible.role: Accessible.EditableText; Accessible.name: qsTr("Quick reply to agent")
                        Keys.onEscapePressed: focus = false
                        onAccepted: sender.send(card.activeAddr, text)
                        HerdrLabel {
                            anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                            visible: !replyInput.text && !replyInput.activeFocus
                            text: qsTr("Quick reply to agent…"); size: "xs"; strong: false; color: Theme.muted
                        }
                    }
                }
                Rectangle {
                    readonly property bool canSend: replyInput.text.trim().length > 0 && !sender.busy
                    Layout.preferredWidth: sendLbl.implicitWidth + 14; Layout.preferredHeight: 24; radius: Theme.corner(5)
                    color: canSend ? Theme.signal : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.7)
                    border.width: 1; border.color: canSend ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                    HerdrLabel { id: sendLbl; anchors.centerIn: parent; text: sender.busy ? "…" : qsTr("SEND"); size: "xs"; color: parent.canSend ? Theme.base : Theme.muted }
                    HoverHandler { cursorShape: parent.canSend ? Qt.PointingHandCursor : Qt.ArrowCursor }
                    PanelAction { anchors.fill: parent; enabled: parent.canSend; label: qsTr("Send quick reply"); onActivated: sender.send(card.activeAddr, replyInput.text) }
                }
            }
            HerdrLabel { visible: sender.lastError !== ""; Layout.fillWidth: true; text: sender.lastError; size: "xs"; color: Theme.warning }
        }

        RowLayout {   // 4. action strip
            Layout.fillWidth: true
            Layout.leftMargin: 10; Layout.rightMargin: 10; Layout.bottomMargin: 10
            spacing: 8
            Rectangle {
                Layout.preferredWidth: jumpLabel.implicitWidth + 18; Layout.preferredHeight: 20; radius: Theme.corner(5)
                color: jumpHover.hovered ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18) : "transparent"
                border.width: 1; border.color: Theme.signal
                HerdrLabel { id: jumpLabel; anchors.centerIn: parent; text: qsTr("JUMP ↗"); size: "xs"; color: Theme.signal }
                HoverHandler { id: jumpHover; cursorShape: Qt.PointingHandCursor }
                PanelAction { anchors.fill: parent; label: qsTr("Jump to agent"); onActivated: card.jump(card.activeAgent) }
            }
            Item {
                visible: card.activeAgent && card.activeAgent.state === "needs"
                Layout.preferredWidth: ackLabel.implicitWidth + 14
                Layout.preferredHeight: 20
                Rectangle { anchors.fill: parent; radius: Theme.corner(5); color: ackHover.hovered ? Theme.elevated : "transparent"; border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16) }
                HerdrLabel { id: ackLabel; anchors.centerIn: parent; text: qsTr("ACK"); size: "xs"; color: Theme.textSecondary }
                HoverHandler { id: ackHover; cursorShape: Qt.PointingHandCursor }
                PanelAction { anchors.fill: parent; label: qsTr("Acknowledge agent"); onActivated: if (card.activeAddr) HerdrService.acknowledge(card.activeAddr) }
            }
            Item { Layout.fillWidth: true }
            HerdrLabel { text: qsTr("↵ JUMP"); size: "xs"; color: Theme.textSecondary }
        }
    }
}
