pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "content"

ColumnLayout {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null
    property var widgetData: ({})
    property bool isFrameless: false
    spacing: 4

    readonly property string vis: widgetVisual ? widgetVisual.visual : "original"
    readonly property real ts: widgetVisual ? widgetVisual.typeScale : 1
    readonly property bool compact: widgetVisual ? widgetVisual.compact : false
    readonly property int nameWeight: vis === "stencil" || vis === "brutalist" ? Font.Bold
        : vis === "editorial" ? Font.Light
        : vis === "technical" || vis === "wireframe" ? Font.Medium : Font.DemiBold
    readonly property real nameTracking: vis === "brutalist" ? -0.3
        : vis === "editorial" ? 0.4 : vis === "technical" ? 0.2 : 0

    UsersDemand { service: HerdrService; active: root.visible }

    // Honor the machine filter, including idle terminals. Keep focus targets
    // stationary when the service reorders workspaces by urgency.
    readonly property var rows: {
        const list = []
        if (HerdrService.available) {
            for (const space of HerdrService.allWorkspaces)
                list.push(...space.agents)
        }
        return list.sort((a, b) => a.address.localeCompare(b.address))
    }

    function segmentsFor(address) {
        const lanes = HerdrService.miniTraceLanes || []
        for (let i = 0; i < lanes.length; i++) {
            if (lanes[i] && lanes[i].id === address) return lanes[i].segments || []
        }
        return []
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        VisualMark {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 6
            Layout.preferredHeight: 6
            visualCtx: root.widgetVisual
            shape: root.vis === "stencil" || root.vis === "brutalist" ? "square" : "dot"
            color: root.rows.length > 0 ? root.widgetInk.textSecondary : root.widgetInk.muted
            active: root.rows.length > 0
        }
        Text {
            text: root.rows.length ? qsTr("Agents · %1").arg(root.rows.length) : qsTr("Agents")
            color: root.widgetInk.text
            font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeSm * root.ts); weight: root.nameWeight; letterSpacing: root.nameTracking }
        }
        Item { Layout.fillWidth: true }
        Text {
            visible: root.rows.length > 0
            text: qsTr("%1 working · %2 done").arg(HerdrService.workingCount).arg(HerdrService.doneCount)
            color: root.widgetInk.textSecondary
            font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeXs * root.ts) }
        }
    }

    VisualDivider {
        visualCtx: root.widgetVisual
        Layout.fillWidth: true
        Layout.preferredHeight: root.vis === "original" ? 1 : 7
        color: root.widgetVisual
            ? Qt.rgba(root.widgetInk.text.r, root.widgetInk.text.g, root.widgetInk.text.b, 0.14) : Theme.hairline
        accent: root.widgetVisual ? root.widgetInk.text : Theme.prismPrimary
        tertiary: root.widgetVisual ? root.widgetInk.signal : Theme.prismTertiary
    }

    Text {
        visible: root.rows.length === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: HerdrService.available ? qsTr("No live agents") : HerdrService.missing ? qsTr("Herdr is not installed") : qsTr("Herdr offline · Start herdr-app")
        color: root.widgetInk.textSecondary
        font { family: Theme.fontMono; pixelSize: Theme.sizeSm }
    }

    ListView {
        id: listView
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: count > 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        snapMode: ListView.SnapToItem
        readonly property real rowHeight: height / Math.max(1, Math.floor(height / 30))
        // Updating elapsed time must not recreate delegates or reset scrolling.
        model: root.rows.length
        delegate: Item {
            id: row
            required property int index
            readonly property var agent: root.rows[index] || ({})
            readonly property string status: agent.state || ""
            readonly property string label: status === "fault" ? qsTr("[!] Error")
                : status === "needs" ? qsTr("Waiting for you") : status === "working" ? qsTr("Working")
                : status === "done" ? qsTr("Done") : qsTr("Idle")
            readonly property color ink: status === "fault" ? root.widgetInk.warning
                : status === "working" ? root.widgetInk.nominal : status === "needs" ? root.widgetInk.signal : root.widgetInk.textSecondary
            width: listView.width
            height: listView.rowHeight

            InkPointerReaction {
                visible: !root.isFrameless
                enabled: !root.isFrameless
                z: 0; radius: Theme.corner(5); showRail: false
            }
            RowLayout {
                anchors { fill: parent; leftMargin: 4; rightMargin: 4 }
                spacing: 6
                VisualMark {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    visualCtx: root.widgetVisual
                    shape: row.status === "working" ? "ring"
                        : (row.status === "needs" || row.status === "fault") ? "square" : "dot"
                    color: row.ink
                    active: row.status === "needs" || row.status === "fault" || row.status === "working"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        textFormat: Text.PlainText
                        Layout.fillWidth: true
                        text: row.agent.appName || ""
                        color: root.widgetInk.text
                        elide: Text.ElideRight
                        font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeMd * root.ts); weight: root.nameWeight; letterSpacing: root.nameTracking }
                    }
                    Text {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        text: (row.agent.address || "") + " · " + (row.agent.spaceName || "")
                        color: root.widgetInk.textSecondary
                        elide: Text.ElideMiddle
                        font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeSm * root.ts) }
                    }
                }
                ActivityTrail {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: Math.max(20, Math.min(root.compact ? 26 : 40, root.width * 0.16))
                    Layout.preferredHeight: 10
                    visualCtx: root.widgetVisual
                    segments: root.segmentsFor(row.agent.address)
                    fallbackState: row.status
                    description: qsTr("%1 activity over the last hour").arg(row.agent.appName || row.agent.address || qsTr("Agent"))
                    inkNeeds: root.widgetInk.signal
                    inkFault: root.widgetInk.warning
                    inkWorking: root.widgetInk.nominal
                    inkQuiet: root.widgetInk.muted
                    secondary: root.widgetVisual ? root.widgetInk.nominal : Theme.prismSecondary
                    tertiary: root.widgetVisual ? root.widgetInk.signal : Theme.prismTertiary
                }
                HazardBar {
                    visible: row.status === "fault"
                    variant: "warning"
                    Layout.preferredWidth: 12
                    Layout.preferredHeight: 8
                }
                Text {
                    textFormat: Text.PlainText
                    text: row.label
                    color: row.ink
                    font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeSm * root.ts); weight: Font.Bold }
                }
                Text {
                    Layout.minimumWidth: 28
                    horizontalAlignment: Text.AlignRight
                    text: row.agent.sinceMs > 0 ? HerdrService.fmtWait(row.agent.waitS) : "—"
                    color: root.widgetInk.textSecondary
                    font { family: Theme.fontMono; pixelSize: Math.round(Theme.sizeSm * root.ts) }
                }
            }

            WidgetAction {
                focusInk: root.widgetInk.signal
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                property string pressedAddress: ""
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Focus %1 %2, %3").arg(row.agent.appName || "").arg(row.agent.address || "").arg(row.label)
                onInvoked: HerdrService.jumpToAgent(row.agent.address, false)
                onPressed: pressedAddress = row.agent.address
                pointerValid: pressedAddress === row.agent.address
            }
        }
    }
}
