import QtQuick
import QtQuick.Layouts
import qs.services

// Drawer header (22px): view tabs · machine pills (workspaces) or zoom pills (trace) · pin · ESC.
Item {
    id: hdr
    property int tab: 0
    property string machine: "ALL"
    property string zoom: "1H"
    property bool pinned: false
    signal tabPicked(int index)
    signal machinePicked(string name)
    signal zoomPicked(string name)
    signal pinToggled()
    signal closeRequested()

    readonly property var pills: tab === 0
        ? (HerdrService.machines.length > 1 ? ["ALL"].concat(HerdrService.machines.map(m => m.toUpperCase())) : [])
        : ["1H", "6H", "24H"]
    implicitHeight: 22

    RowLayout {
        anchors.fill: parent
        spacing: 12
        Repeater {
            model: [qsTr("01 // WORKSPACES"), qsTr("02 // TRACE")]
            delegate: Item {
                id: tabItem
                required property string modelData
                required property int index
                Layout.preferredHeight: 22
                Layout.preferredWidth: tabLabel.implicitWidth
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData
                HerdrLabel { id: tabLabel; anchors.verticalCenter: parent.verticalCenter; text: tabItem.modelData; size: "xs"
                             color: hdr.tab === tabItem.index ? Theme.text : Theme.muted }
                Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: 2; width: parent.width; height: 2
                            color: Theme.signal; visible: hdr.tab === tabItem.index }
                TapHandler { onTapped: hdr.tabPicked(tabItem.index) }
            }
        }
        Item { Layout.fillWidth: true }
        Repeater {
            model: hdr.pills
            delegate: Rectangle {
                id: pill
                required property string modelData
                readonly property bool on: hdr.tab === 0 ? hdr.machine === modelData : hdr.zoom === modelData
                Layout.preferredHeight: 14
                Layout.preferredWidth: pillLabel.implicitWidth + 10
                color: on ? Theme.signal : "transparent"
                border.width: 1
                border.color: on ? Theme.signal : Theme.hairline
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData
                HerdrLabel { id: pillLabel; anchors.centerIn: parent; text: pill.modelData; size: "xs"; color: pill.on ? Theme.base : Theme.muted }
                TapHandler { onTapped: hdr.tab === 0 ? hdr.machinePicked(pill.modelData) : hdr.zoomPicked(pill.modelData) }
            }
        }
        HerdrLabel {
            text: "◆ PIN"; size: "xs"
            color: hdr.pinned ? Theme.signal : Theme.muted
            Accessible.role: Accessible.CheckBox
            Accessible.name: qsTr("Pin drawer open")
            TapHandler { onTapped: hdr.pinToggled() }
        }
        HerdrLabel {
            text: "ESC"; size: "xs"; color: Theme.muted
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Close")
            TapHandler { onTapped: hdr.closeRequested() }
        }
    }
}
