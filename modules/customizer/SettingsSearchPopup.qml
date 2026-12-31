pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components
import "SettingsIndex.js" as SettingsIndex
import "SettingsCommon.js" as Common

// SettingsSearchPopup — results under the Ctrl+K field. A hit switches tab, scrolls the row into view and
// flashes its card; the popup lives after the Flickable so it paints above the settings content.
Rectangle {
    id: root
    required property var flick
    required property var contentArea
    required property Item below
    property var highlightOverlay: null
    property int rev: 0

    readonly property var results: Ui.settingsSearchResults
    property bool allowed: true              // taken apart, the stage shows the results (modules/apart/ApartSearch.qml)
    visible: allowed && Ui.settingsQuery.trim().length > 0
    anchors.top: root.below.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.margins: 12
    anchors.topMargin: 6
    height: Math.min(7, Math.max(1, root.results.length)) * 32 + 10
    color: Theme.surface
    radius: Theme.corner(8)
    border.width: 1
    border.color: Theme.signal
    z: 60

    signal lost()        // what was asked for is not on a page built so far: build them all
    function jumpIndex(n) { root.jumpEntry(root.results[n]) }
    // what is not a setting (SettingsCommon.DOORS): Settings makes way and it opens
    function openDoor(act) {
        Ui.settingsOpen = false
        if (act === "wallpaper") Ui.wallpaperOpen = true
        else if (act === "skins") Ui.skinsOpen = true
        else if (act === "editBar") Ui.editMode = true
        else if (act === "control") Ui.controlCentreAsked()
        else if (act === "displays") Ui.displaysOpen = true
        else if (act === "notifs") Ui.notificationsOpen = true
        else if (act === "music") Ui.musicOpen = true
        else if (act === "clipboard") { Ui.launcherMode = "clip"; Ui.launcherOpen = true }
        else if (act === "notes") Ui.notesOpen = true
        else if (act === "power") Ui.powerOpen = true
    }
    // one of SettingsCommon by itself, from the lists in modules/apart. Its page may still have to load
    function jumpCommon(c) {
        if (c.act) { root.openDoor(c.act); return }
        Ui.settingsTab = c.at
        commonTimer.want = c; commonTimer.tries = 0; commonTimer.restart()
    }
    Timer {
        id: commonTimer
        property var want: null
        property int tries: 0
        interval: 40
        onTriggered: {
            if (!want || !Ui.settingsOpen) { want = null; return }
            const e = SettingsIndex.commonEntry(want) || (++tries < 60 ? null : Ui.settingsCardEntry(want.c))
            if (!e && tries < 60) { if (tries === 4) root.lost(); restart(); return }
            want = null
            root.jumpEntry(e)
        }
    }
    function jumpEntry(e) {
        if (!e) return
        if (e.kind === "door") { root.openDoor(e.act); return }
        Ui.settingsTab = e.tab
        Ui.settingsQuery = ""
        Ui.settingsIndex = 0
        Ui.settingsSearchError = ""
        rowTimer.want = ""
        jumpTimer.entry = e
        jumpTimer.tries = 0
        if (e.kind === "module") {                       // an option inside one module (ModuleFind): open that module first
            if (e.item.openModule()) { jumpTimer.entry = null; rowTimer.want = e.item.landsOn; rowTimer.tries = 0; rowTimer.restart(); return }
            jumpTimer.entry = Ui.settingsCardEntry(e.card)
        }
        jumpTimer.restart()
    }
    Timer {
        id: rowTimer
        property string want: ""
        property int tries: 0
        interval: 50
        onTriggered: {
            if (!want || !Ui.settingsOpen) return
            const e = SettingsIndex.rowOf(want) || (++tries < 40 ? null : Ui.settingsCardEntry("Bar modules"))
            if (!e) { if (tries === 4) root.lost(); restart(); return }
            want = ""
            jumpTimer.entry = e; jumpTimer.tries = 0; jumpTimer.restart()
        }
    }
    function jumpCurrent() { root.jumpIndex(Math.max(0, Math.min(root.results.length - 1, Ui.settingsIndex))) }
    onResultsChanged: if (Ui.settingsIndex >= results.length) Ui.settingsIndex = Math.max(0, results.length - 1)

    // an old name for a card that moved ("bar/clock", "privacy"): SettingsNav names the card, this opens it and scrolls to
    // it. The pages may still be loading, so it waits for the card to register.
    function jumpToCard() {
        const want = Ui.settingsJumpCard
        if (!want || !Ui.settingsOpen) return
        const e = Ui.settingsCardEntry(want)
        if (!e && ++cardTimer.tries < 40) { if (cardTimer.tries === 4) root.lost(); cardTimer.restart(); return }
        cardTimer.tries = 0
        Ui.settingsJumpCard = ""
        if (!e) return
        jumpTimer.entry = e
        jumpTimer.tries = 0
        jumpTimer.restart()
    }
    Timer { id: cardTimer; property int tries: 0; interval: 50; onTriggered: root.jumpToCard() }
    Connections {
        target: Ui
        function onSettingsJumpCardChanged() { if (Ui.settingsJumpCard) { cardTimer.tries = 0; cardTimer.restart() } }
        function onSettingsOpenChanged() { if (Ui.settingsOpen) cardTimer.restart(); else Ui.settingsJumpCard = "" }
    }
    Component.onCompleted: cardTimer.restart()

    Timer {
        id: jumpTimer
        interval: 50
        property var entry: null
        property int tries: 0
        onTriggered: {
            if (!entry || !Ui.settingsOpen) { entry = null; return }
            // a card hidden by its own condition (e.g. a classic-bar-only card under a themed bar) never shows: stop
            if (++tries > 20) { Ui.settingsSearchError = qsTr("Setting is unavailable in the current mode: %1").arg(entry.label); entry = null; return }
            if (!entry.item) { Ui.settingsSearchError = qsTr("Setting is no longer available"); entry = null; return }
            const card = entry.cardItem || entry.item
            for (let p = entry.item; p; p = p.parent) {
                if (typeof p.reveal === "function" && p.chips && p.chips.current !== p.settingsSection) { p.reveal(); jumpTimer.restart(); return }
                if (p.advanced && !Ui.settingsAdvanced) { Ui.settingsAdvanced = true; jumpTimer.restart(); return }
                if (p !== entry.item && p.settingsFold === true && !p.open) { p.open = true; jumpTimer.restart(); return }
                if (p.settingsCard !== undefined && p.open === false) { p.open = true; jumpTimer.restart(); return }
            }
            if (entry.cardItem && !entry.cardItem.visible) { Ui.settingsAdvanced = true; jumpTimer.restart(); return }
            if (entry.cardItem && entry.cardItem.open === false) { entry.cardItem.open = true; jumpTimer.restart(); return }
            if (!entry.item.visible && entry.off && entry.cardItem?.visible) {     // it says how to bring it out, on top of its page
                Ui.settingsSearchError = entry.off
                root.flick.contentY = 0
                if (root.highlightOverlay) root.highlightOverlay.highlight(entry.cardItem)
                entry = null; return
            }
            if (!entry.item.visible) { Ui.settingsSearchError = qsTr("Setting is hidden by the current mode: %1").arg(entry.label); entry = null; return }
            const y = entry.item.mapToItem(root.contentArea, 0, 0).y
            root.flick.contentY = Math.max(0, Math.min(Math.max(0, root.flick.contentHeight - root.flick.height), y - 64))
            if (entry.item.unavailableReason) Ui.settingsSearchError = entry.item.unavailableReason
            if (card && card.flash) card.flash()
            if (root.highlightOverlay && entry.item) root.highlightOverlay.highlight(entry.item)
            entry = null
        }
    }

    ListView {
        id: resultsView
        anchors.fill: parent
        anchors.margins: 4
        clip: true
        spacing: 2
        model: root.results
        currentIndex: Ui.settingsIndex
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: ChameleonScrollBar {}
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            width: resultsView.width
            height: 30
            radius: Theme.corner(4)
            color: row.index === Ui.settingsIndex ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                 : (hov.containsMouse ? Theme.base : "transparent")
            border.width: row.index === Ui.settingsIndex ? 1 : 0
            border.color: Theme.signal

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 6
                CustomizerLabel {
                    Layout.fillWidth: true
                    text: row.modelData.label + (row.modelData.item?.unavailableReason ? " · " + qsTr("Unavailable") : "")
                    color: Theme.text
                    font.pixelSize: Theme.sizeText
                    elide: Text.ElideRight
                }
                CustomizerLabel {                    // "THEME › MOTION" on the first hit of each group
                    readonly property string group: SettingsIndex.groupOf(row.modelData)
                    readonly property bool first: row.index === 0 || SettingsIndex.groupOf(root.results[row.index - 1]) !== group
                    text: first ? group : String(row.modelData.card || "").toUpperCase()
                    color: first ? Theme.textSecondary : Theme.muted
                    font.pixelSize: Theme.sizeText
                    elide: Text.ElideRight
                    Layout.maximumWidth: 190
                }
            }

            MouseArea {
                id: hov
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: row.modelData.label
                Accessible.onPressAction: root.jumpIndex(row.index)
                onEntered: Ui.settingsIndex = row.index
                onClicked: root.jumpIndex(row.index)
            }
        }
    }

    CustomizerLabel {
        visible: root.results.length === 0
        anchors.centerIn: parent
        text: qsTr("NO MATCHING SETTINGS")
        color: Theme.muted
        font.pixelSize: Theme.sizeText
    }
}
