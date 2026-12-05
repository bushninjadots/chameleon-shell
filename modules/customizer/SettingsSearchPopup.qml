import QtQuick
import QtQuick.Layouts
import qs.services
import "SettingsIndex.js" as SettingsIndex

// SettingsSearchPopup — results under the Ctrl+K field. A hit switches tab, scrolls the row into view and
// flashes its card; the popup lives after the Flickable so it paints above the settings content.
Rectangle {
    id: root
    required property var flick
    required property var contentArea
    required property Item below

    readonly property var results: SettingsIndex.search(Ui.settingsQuery)
    visible: Ui.settingsQuery.trim().length > 0
    anchors.top: root.below.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.margins: 12
    anchors.topMargin: 6
    height: Math.min(7, Math.max(1, root.results.length)) * 26 + 10
    color: Theme.surface
    border.width: 1
    border.color: Theme.signal
    z: 60

    function jumpIndex(n) {
        const e = root.results[n]
        if (!e) return
        Ui.settingsTab = e.tab
        Ui.settingsQuery = ""
        Ui.settingsIndex = 0
        jumpTimer.entry = e
        jumpTimer.restart()
    }
    function jumpCurrent() { root.jumpIndex(Ui.settingsIndex) }

    Timer {
        id: jumpTimer
        interval: 50
        property var entry: null
        onTriggered: {
            if (!entry) return
            const card = entry.cardItem || entry.item
            // a hit inside a closed section: open that section first (SettingsSection.reveal), then retry
            for (let p = entry.item; p; p = p.parent) if (typeof p.reveal === "function" && p.chips && p.chips.current !== p.settingsSection) { p.reveal(); jumpTimer.restart(); return }
            if (entry.cardItem && !entry.cardItem.visible) { Ui.settingsAdvanced = true; jumpTimer.restart(); return }
            if (entry.cardItem && entry.cardItem.open === false) { entry.cardItem.open = true; jumpTimer.restart(); return }
            const y = entry.item.mapToItem(root.contentArea, 0, 0).y
            root.flick.contentY = Math.max(0, Math.min(root.flick.contentHeight - root.flick.height, y - 60))
            if (card && card.flash) card.flash()
            entry = null
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 5
        spacing: 2

        Repeater {
            model: root.results
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: parent.width
                height: 24
                color: index === Ui.settingsIndex ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                     : (hov.containsMouse ? Theme.base : "transparent")
                border.width: index === Ui.settingsIndex ? 1 : 0
                border.color: Theme.signal

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 6
                    CustomizerLabel {
                        Layout.fillWidth: true
                        text: row.modelData.label
                        color: Theme.text
                        font.pixelSize: Theme.sizeRead
                        elide: Text.ElideRight
                    }
                    CustomizerLabel {                    // "STYLE › MOTION" on the first hit of each group
                        readonly property string group: SettingsIndex.groupOf(row.modelData)
                        readonly property bool first: row.index === 0 || SettingsIndex.groupOf(root.results[row.index - 1]) !== group
                        text: first ? group : String(row.modelData.card || "").toUpperCase()
                        color: first ? Theme.textSecondary : Theme.muted
                        font.pixelSize: Theme.sizeRead
                        elide: Text.ElideRight
                        Layout.maximumWidth: 150
                    }
                }

                MouseArea {
                    id: hov
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: row.modelData.label
                    onEntered: Ui.settingsIndex = row.index
                    onClicked: root.jumpIndex(row.index)
                }
            }
        }
    }

    CustomizerLabel {
        visible: root.results.length === 0
        anchors.centerIn: parent
        text: qsTr("NO MATCHING SETTINGS")
        color: Theme.muted
        font.pixelSize: Theme.sizeRead
    }
}
