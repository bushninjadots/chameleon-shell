pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

Item {
    id: root

    readonly property int rowHeight: 44
    readonly property real naturalHeight: Math.max(72, Math.min(360, queueList.count * rowHeight))
    property string selectedAddress: ""

    function activateCurrent() {
        const row = HerdrService.queue[queueList.currentIndex]
        if (!row) return
        HerdrService.jumpToAgent(row.address, true)
    }
    function acknowledgeCurrent() {
        const row = HerdrService.queue[queueList.currentIndex]
        if (row) HerdrService.acknowledge(row.address)
    }
    function moveTo(index) {
        if (queueList.count > 0) {
            queueList.currentIndex = Math.max(0, Math.min(queueList.count - 1, index))
            selectedAddress = HerdrService.queue[queueList.currentIndex].address
        }
    }

    onVisibleChanged: if (root.visible && queueList.count) queueList.forceActiveFocus()

    ListView {
        id: queueList
        anchors.fill: parent
        clip: true
        focus: true
        model: HerdrService.queue
        keyNavigationEnabled: false
        currentIndex: -1
        Accessible.role: Accessible.List
        Accessible.name: qsTr("Agents waiting for attention")
        Component.onCompleted: {
            if (queueList.count > 0) {
                queueList.currentIndex = 0
                root.selectedAddress = HerdrService.queue[0].address
            }
        }
        onModelChanged: Qt.callLater(() => {
            const rows = HerdrService.queue || []
            const selected = rows.findIndex(agent => agent.address === root.selectedAddress)
            if (selected >= 0) {
                queueList.currentIndex = selected
                queueList.positionViewAtIndex(selected, ListView.Contain)
            } else if (queueList.count > 0) {
                queueList.currentIndex = Math.max(0, Math.min(queueList.currentIndex, queueList.count - 1))
                root.selectedAddress = rows[queueList.currentIndex].address
            }
        })
        onCountChanged: {
            if (queueList.count === 0) queueList.currentIndex = -1
            else if (queueList.currentIndex < 0) queueList.currentIndex = 0
            else if (queueList.currentIndex >= queueList.count) queueList.currentIndex = queueList.count - 1
        }

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool fault: modelData.state === "fault"
            width: queueList.width
            height: root.rowHeight
            Accessible.name: qsTr("%1%2, %3, %4, %5")
                .arg(fault ? "[!] " : "").arg(modelData.app).arg(modelData.spaceName).arg(modelData.summary).arg(HerdrService.fmtWait(modelData.waitS))
            Accessible.role: Accessible.ListItem

            Rectangle {
                radius: Theme.corner(6)
                visible: row.index === queueList.currentIndex || rowHover.hovered
                color: row.index === queueList.currentIndex ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.78)
                     : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.48)
                border.width: row.index === queueList.currentIndex ? 1 : 0
                border.color: row.fault ? Theme.warning : Theme.signal
                anchors.fill: parent
            }
            InkPointerReaction { z: 0; radius: Theme.corner(6); selected: row.index === queueList.currentIndex; showRail: row.index === queueList.currentIndex }

            RowLayout {
                spacing: 8
                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }

                HerdrLabel {
                    text: HerdrService.fmtWait(row.modelData.waitS)
                    size: "xs"
                    color: row.fault ? Theme.warning : Theme.muted
                    Layout.preferredWidth: 34
                    Accessible.ignored: true
                }
                ColumnLayout {
                    spacing: 1
                    Layout.fillWidth: true
                    RowLayout {
                        spacing: 6
                        Layout.fillWidth: true
                        HerdrLabel {
                            text: (row.fault ? "[!] " : "") + row.modelData.app
                            size: "sm"
                            color: row.fault ? Theme.warning : Theme.signal
                            Accessible.ignored: true
                        }
                        HerdrLabel {
                            text: row.modelData.spaceName + (row.modelData.isChild ? " · " + qsTr("helper") : "")
                            size: "xs"
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            Accessible.ignored: true
                        }
                    }
                    HerdrLabel {
                        text: row.modelData.summary || row.modelData.address
                        size: "xs"
                        color: Theme.text
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Accessible.ignored: true
                    }
                }
            }
            HoverHandler { id: rowHover }
            TapHandler {
                onTapped: {
                    queueList.currentIndex = row.index
                    root.selectedAddress = row.modelData.address
                    queueList.forceActiveFocus()
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: queueList.count === 0
            text: qsTr("No agent is waiting.")
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeRead
        }

        Keys.onPressed: event => {
            const key = event.key
            if (key === Qt.Key_Down || key === Qt.Key_J) root.moveTo(queueList.currentIndex + 1)
            else if (key === Qt.Key_Up || key === Qt.Key_K) root.moveTo(queueList.currentIndex - 1)
            else if (key === Qt.Key_Home) root.moveTo(0)
            else if (key === Qt.Key_End) root.moveTo(queueList.count - 1)
            else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) root.activateCurrent()
            else if (key === Qt.Key_X) root.acknowledgeCurrent()
            else if (key === Qt.Key_A) HerdrService.acknowledgeAll()
            else return
            event.accepted = true
        }
    }
}
