pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "content"
import "herdr"
import "../../services/herdr/HeartBeat.js" as HB

// HeartMonitorWidget — the agents as a heart monitor, the "heart" layout of the Agents widget: one line of pulse for each, its
// helpers in thinner lines below. A click opens that agent's terminal. Three forms, chosen by the room there is: a wide
// monitor, a tall one, and only the agent that needs you (HeartBeat.layout).
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    readonly property bool moves: visible && !Theme.reducedMotion && (widgetVisual ? widgetVisual.motionOn : true)
    readonly property bool contour: Boolean(widgetVisual?.contour)
    readonly property color contourColor: widgetVisual?.contourColor ?? Theme.base

    UsersDemand { service: HerdrService; active: root.visible }
    readonly property var list: HerdrService.available ? HB.rows(HerdrService.allWorkspaces) : []
    readonly property var plan: HB.layout(list, width, height)
    readonly property bool beating: plan.rows.some(r => r.agent.state === "needs" || r.agent.state === "working")

    // one trip of the bright point takes five seconds, for all lines
    property real sweep: 0
    Timer {
        interval: 33; repeat: true
        running: root.moves && root.beating
        property real last: 0
        onRunningChanged: last = 0
        onTriggered: { const now = Date.now(); if (last > 0) root.sweep = (root.sweep + Math.min(200, now - last) / 5200) % 1; last = now }
    }

    component Words: Text {
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: root.widgetInk.text
        style: root.contour ? Text.Outline : Text.Normal
        styleColor: root.contourColor
        font { family: Theme.font; pixelSize: Math.round(Theme.sizeLg * (root.widgetVisual?.typeScale ?? 1)); weight: Font.DemiBold; features: Theme.fontFeatures }
    }

    Words {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width)
        visible: root.plan.rows.length === 0
        text: HerdrService.available ? qsTr("No agents at work") : HerdrService.missing ? qsTr("Herdr is not installed") : qsTr("Herdr is offline")
        color: root.widgetInk.textSecondary
    }

    Repeater {
        model: root.plan.rows.length            // a count: a new minute does not rebuild the lines
        Item {
            id: row
            required property int index
            readonly property var entry: root.plan.rows[index] || ({ agent: {}, helper: false, y: 0, h: 0 })
            readonly property var agent: entry.agent
            readonly property bool helper: entry.helper
            readonly property string beat: agent.state || ""
            readonly property string name: agent.title || agent.spaceName || agent.appName || agent.address || ""
            readonly property string word: beat === "needs" ? qsTr("needs you") : beat === "fault" ? qsTr("[!] error") : beat === "done" ? qsTr("done")
                : agent.sinceMs > 0 ? HerdrService.fmtWait(agent.waitS) : qsTr("working")
            readonly property color ink: beat === "needs" ? root.widgetInk.signal : beat === "fault" ? root.widgetInk.warning
                : beat === "working" ? root.widgetInk.nominal : root.widgetInk.textSecondary
            readonly property bool tall: root.plan.form === "tall"
            readonly property bool one: root.plan.form === "one"
            readonly property real side: 6
            readonly property real nameWide: one ? width * 0.52 : Math.min(270, width * 0.42)
            readonly property real wordWide: 78
            y: entry.y; width: root.width; height: entry.h

            Rectangle {
                anchors { fill: parent; topMargin: 1; bottomMargin: 1 }
                radius: Theme.corner(8)
                color: root.widgetInk.text
                opacity: go.containsMouse ? 0.08 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.animMs(140) } }
            }
            Words {
                id: label
                x: row.side + (row.helper ? 16 : 0)
                y: row.tall ? 4 : (parent.height - height) / 2
                width: (row.tall ? parent.width - row.wordWide - row.side * 2 : row.nameWide) - (row.helper ? 16 : 0)
                text: row.name
                font.weight: row.helper ? Font.Medium : row.beat === "needs" ? Font.ExtraBold : Font.DemiBold
                color: row.helper ? root.widgetInk.textSecondary : root.widgetInk.text
            }
            HeartTrace {
                x: row.tall ? row.side : label.x + label.width + 12
                y: row.tall ? label.y + label.height + 1 : 2
                width: (row.tall ? parent.width : parent.width - (row.one ? 0 : row.wordWide)) - x - row.side
                height: row.tall ? parent.height - y - 3 : parent.height - 4
                address: row.agent.address || ""
                beat: row.beat
                ink: row.ink
                tip: root.widgetInk.text
                weight: row.helper ? 1.4 : row.beat === "needs" ? 2.4 : 2
                sweep: root.moves ? root.sweep : 2
            }
            HazardBar {
                visible: row.beat === "fault"
                variant: "warning"
                width: 12; height: 8
                anchors { right: verdict.left; rightMargin: 4; verticalCenter: verdict.verticalCenter }
            }
            Words {
                id: verdict
                visible: !row.one
                anchors { right: parent.right; rightMargin: row.side }
                y: row.tall ? label.y : (parent.height - height) / 2
                width: Math.min(implicitWidth, row.wordWide)
                text: row.word
                color: row.beat === "working" ? root.widgetInk.textSecondary : row.ink
                font.weight: row.beat === "needs" ? Font.ExtraBold : Font.Medium
            }
            WidgetAction {
                id: go
                anchors.fill: parent
                focusInk: root.widgetInk.signal
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                property string pressedAddress: ""
                Accessible.name: qsTr("Open %1, %2").arg(row.name).arg(row.word)
                onPressed: pressedAddress = row.agent.address
                pointerValid: pressedAddress === row.agent.address
                onInvoked: HerdrService.jumpToAgent(row.agent.address, false)
            }
        }
    }
    Words {
        visible: root.plan.more > 0 && root.plan.form !== "one"
        anchors { bottom: parent.bottom; right: parent.right; rightMargin: 6 }
        text: qsTr("%1 more").arg(root.plan.more)
        color: root.widgetInk.textSecondary
        font.pixelSize: Theme.sizeMd
    }
}
