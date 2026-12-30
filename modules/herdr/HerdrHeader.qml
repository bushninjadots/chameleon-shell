pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/herdr/HerdrDecision.js" as Decision

// The tabs and window controls stay on the first row. Filters wrap below them when needed.
Item {
    id: hdr

    property int tab: 0
    property string zoom: "1H"
    property bool pinned: false
    signal tabPicked(int index)
    signal zoomPicked(string name)
    signal pinToggled()
    signal closeRequested()

    readonly property var machineIds: HerdrService.machineIDs || []
    // Queue is global. The machine selector applies to Workspaces and Trace.
    readonly property var pills: (tab !== 2 && machineIds.length > 1 ? [{ id: "", t: qsTr("All"), kind: "m" }].concat(machineIds.map(m => ({ id: m || "@local", t: m ? String(m) : qsTr("This computer"), kind: "m" }))) : [])
        .concat(tab === 1 ? [{ id: "1H", t: "1 h", kind: "z" }, { id: "6H", t: "6 h", kind: "z" }, { id: "24H", t: "24 h", kind: "z" }] : [])

    readonly property real filterWidth: pills.reduce((total, pill) =>
        total + Math.ceil(pillFont.advanceWidth(pill.t)) + 12, Math.max(0, pills.length - 1) * filters.spacing)
    readonly property bool filtersBelow: pills.length > 0
        && filterWidth + tabs.implicitWidth + actions.implicitWidth + 24 > width
    implicitHeight: 24 + (filtersBelow ? filters.implicitHeight + 4 : 0)

    HerdrLabel { id: pillStyle; visible: false; size: "xs" }
    FontMetrics { id: pillFont; font: pillStyle.font }

    RowLayout {
        id: tabs
        height: 24
        spacing: 12

        Repeater {
            model: [qsTr("Workspaces"), qsTr("Trace"), qsTr("Waiting")]
            delegate: Item {
                id: tabItem
                required property string modelData
                required property int index
                readonly property bool on: hdr.tab === index
                Layout.preferredHeight: 24
                Layout.preferredWidth: tabLabel.implicitWidth
                HerdrLabel {
                    id: tabLabel
                    anchors.verticalCenter: parent.verticalCenter
                    text: tabItem.modelData
                    size: "xs"
                    color: tabItem.on ? Theme.text : Theme.textSecondary
                }
                Rectangle {
                    anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                    height: 2
                    color: Theme.signal
                    visible: tabItem.on
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                PanelAction { anchors.fill: parent; label: tabItem.modelData; Accessible.role: Accessible.PageTab; Accessible.checked: tabItem.on; onActivated: hdr.tabPicked(tabItem.index) }
            }
        }
    }
    Flow {
        id: filters
        x: hdr.filtersBelow ? 0 : actions.x - width - 12
        y: hdr.filtersBelow ? 26 : 5
        width: hdr.filtersBelow ? hdr.width : hdr.filterWidth
        spacing: 6
        Repeater {
            model: hdr.pills
            delegate: Rectangle {
                id: pill
                required property var modelData
                readonly property bool on: modelData.kind === "m" ? (HerdrService.machineFilter || "") === modelData.id : hdr.zoom === modelData.id
                height: 16
                width: Math.min(filters.width, Math.ceil(pillFont.advanceWidth(modelData.t)) + 12)
                radius: Theme.corner(5)
                color: on ? Theme.signal : pillHover.hovered ? Theme.elevated : "transparent"
                border { width: 1; color: on ? Theme.signal : Theme.outlineOf(Theme.text, 0.16) }
                HerdrLabel { id: pillLabel; anchors.centerIn: parent; width: pill.width - 10; horizontalAlignment: Text.AlignHCenter; text: pill.modelData.t; size: "xs"; color: pill.on ? Theme.base : Theme.textSecondary }
                HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }
                PanelAction {
                    anchors.fill: parent
                    label: pill.modelData.t
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: pill.on
                    onActivated: {
                        if (pill.modelData.kind === "m") HerdrService.setMachineFilter(pill.modelData.id)
                        else hdr.zoomPicked(pill.modelData.id)
                    }
                }
            }
        }
    }
    RowLayout {
        id: actions
        anchors.right: parent.right
        height: 24
        spacing: 12
        HerdrLabel {
            visible: !hdr.filtersBelow
            text: Decision.progressSummary(HerdrService.workingCount, HerdrService.needsYouCount, HerdrService.doneCount)
            size: "xs"; strong: false; color: HerdrService.needsYouCount > 0 ? Theme.signal : Theme.muted
        }
        HerdrLabel {
            text: hdr.pinned ? "◆ Pinned" : "◆ Pin"
            size: "xs"
            color: hdr.pinned ? Theme.signal : Theme.textSecondary
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            PanelAction { anchors.fill: parent; label: qsTr("Pin drawer open"); Accessible.role: Accessible.CheckBox; Accessible.checked: hdr.pinned; onActivated: hdr.pinToggled() }
        }
        HerdrLabel {
            text: "×"
            size: "md"
            color: closeHover.hovered ? Theme.text : Theme.textSecondary
            HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
            PanelAction { anchors.fill: parent; label: qsTr("Close"); onActivated: hdr.closeRequested() }
        }
    }
}
