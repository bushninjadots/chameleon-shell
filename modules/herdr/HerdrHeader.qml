pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// Drawer header (24px): WORKSPACES | TRACE tabs (2px signal underline) · machine pills (workspaces, >1 machine)
// or 1H/6H/24H zoom pills (trace) · ◆ PIN · ×.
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
    // machine filter on both tabs (trace filters by machine too); zoom pills only on TRACE
    readonly property var pills: (machineIds.length > 1 ? [{ id: "", t: "ALL", kind: "m" }].concat(machineIds.map(m => ({ id: m || "@local", t: m ? String(m).toUpperCase() : qsTr("LOCAL"), kind: "m" }))) : [])
        .concat(tab === 1 ? [{ id: "1H", t: "1H", kind: "z" }, { id: "6H", t: "6H", kind: "z" }, { id: "24H", t: "24H", kind: "z" }] : [])

    implicitHeight: 24
    Layout.preferredHeight: 24

    RowLayout {
        anchors.fill: parent
        spacing: Theme.spaceLg

        Repeater {
            model: [qsTr("WORKSPACES"), qsTr("TRACE")]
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
                PanelAction { anchors.fill: parent; label: tabItem.modelData; Accessible.role: Accessible.PageTab; onActivated: hdr.tabPicked(tabItem.index) }
            }
        }
        Item { Layout.fillWidth: true }
        Repeater {
            model: hdr.pills
            delegate: Rectangle {
                id: pill
                required property var modelData
                readonly property bool on: modelData.kind === "m" ? (HerdrService.machineFilter || "") === modelData.id : hdr.zoom === modelData.id
                Layout.preferredHeight: 14
                Layout.leftMargin: modelData.kind === "z" && modelData.id === "1H" && hdr.machineIds.length > 1 ? 8 : 0   // gap between the two groups
                Layout.preferredWidth: pillLabel.implicitWidth + 10
                color: on ? Theme.signal : pillHover.hovered ? Theme.elevated : "transparent"
                border { width: 1; color: on ? Theme.signal : Theme.hairline }
                HerdrLabel { id: pillLabel; anchors.centerIn: parent; text: pill.modelData.t; size: "xs"; color: pill.on ? Theme.base : Theme.textSecondary }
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
        HerdrLabel {
            text: "◆ PIN"
            size: "xs"
            color: hdr.pinned ? Theme.signalInk : Theme.textSecondary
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
