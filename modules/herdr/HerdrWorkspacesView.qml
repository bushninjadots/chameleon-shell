pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// View 01 // WORKSPACES: urgency-sorted rows grouped by machine (left) + DetailCard with the selected
// workspace's most urgent agent, read live from `hc read` (right). Rows reverse on bottom bars so the
// most urgent one sits next to the bar.
Item {
    id: view
    property string machine: "ALL"
    property bool showDetail: true
    property bool reversed: false
    property int selected: 0
    signal jumped()

    readonly property var shown: HerdrService.workspaces.filter(w => machine === "ALL" || w.machine.toUpperCase() === machine)
    readonly property var current: shown.length ? shown[Math.min(selected, shown.length - 1)] : null
    property var paragraphs: []

    function move(d) { if (shown.length) selected = (selected + d + shown.length) % shown.length }
    function activate() {
        if (!current) return
        HerdrService.jumpToAgent(current.id, current.top.address)
        view.jumped()
    }
    function refreshDetail() {
        if (!showDetail || !current) { paragraphs = []; return }
        HerdrService.readAgentOutput(current.top.address, p => view.paragraphs = p)
    }
    // the model is rebuilt every tick; only a different agent should trigger a new read
    readonly property string currentAddress: current ? current.top.address : ""
    onCurrentAddressChanged: refreshDetail()
    onShowDetailChanged: refreshDetail()
    Component.onDestruction: HerdrService.cancelRead()
    Timer { interval: 4000; repeat: true; running: view.visible && view.showDetail; onTriggered: view.refreshDetail() }

    RowLayout {
        anchors.fill: parent
        spacing: 6
        Column {
            Layout.preferredWidth: view.showDetail ? 195 : parent.width
            Layout.fillHeight: true
            spacing: 3
            HerdrLabel {
                visible: view.shown.length === 0
                width: parent.width
                wrapMode: Text.Wrap
                text: HerdrService.available ? qsTr("No agents running. Start one in Herdr and it appears here.")
                                             : qsTr("Herdr isn't running. Start herdr-app to see your agents.")
                size: "sm"; strong: false; color: Theme.muted
            }
            Repeater {
                model: view.reversed ? view.shown.slice().reverse() : view.shown
                delegate: Column {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property int realIndex: view.reversed ? view.shown.length - 1 - index : index
                    readonly property var prev: realIndex > 0 ? view.shown[realIndex - 1] : null
                    width: parent.width
                    spacing: 3
                    HerdrLabel {
                        visible: HerdrService.machines.length > 1 && (!entry.prev || entry.prev.machine !== entry.modelData.machine)
                        text: entry.modelData.machine.toUpperCase()
                        size: "xs"; color: Theme.muted
                    }
                    HerdrRow {
                        width: parent.width
                        workspace: entry.modelData
                        selected: entry.realIndex === view.selected
                        onHovered: view.selected = entry.realIndex
                        onActivated: { view.selected = entry.realIndex; view.activate() }
                    }
                }
            }
        }
        Rectangle { visible: view.showDetail; Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.hairline }
        ColumnLayout {
            visible: view.showDetail && view.current !== null
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 5
            HerdrLabel { Layout.fillWidth: true; text: view.current ? view.current.top.address + " // " + view.current.name : "" }
            HerdrLabel {
                Layout.fillWidth: true
                size: "xs"
                readonly property var a: view.current ? view.current.top : null
                text: !a ? "" : a.state === "needs" ? "[!] " + qsTr("NEEDS YOU") + " · " + HerdrService.fmtWait(a.waitS)
                     : a.state === "fault" ? "[!] " + qsTr("ERROR") + " · " + HerdrService.fmtWait(a.waitS)
                     : a.state.toUpperCase() + " · " + HerdrService.fmtWait(a.waitS)
                color: !a ? Theme.muted : a.state === "needs" ? Theme.signal : a.state === "fault" ? Theme.warning
                     : a.state === "working" ? Theme.nominal : Theme.muted
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                Column {
                    width: parent.width
                    anchors.bottom: parent.bottom    // newest text stays visible
                    spacing: 5
                    Repeater {
                        model: view.paragraphs
                        delegate: HerdrLabel {
                            required property string modelData
                            required property int index
                            width: parent.width
                            text: modelData
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            strong: false
                            color: index === view.paragraphs.length - 1 ? Theme.text : Theme.textSecondary
                        }
                    }
                }
            }
            HerdrLabel { text: qsTr("↵ JUMP · J/K MOVE · ESC"); size: "xs"; color: Theme.muted }
        }
    }
}
