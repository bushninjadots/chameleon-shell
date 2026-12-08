pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.modules.bento
import qs.modules.island
import qs.services

PanelWindow {
    id: win

    visible: Ui.updatesPanelOpen
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.62)
    WlrLayershell.namespace: "chameleon-updates"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: if (visible) content.forceActiveFocus()
    Component.onCompleted: content.forceActiveFocus()
    UsersDemand { service: UpdatesService; active: win.visible }
    MouseArea { anchors.fill: parent; onClicked: Ui.updatesPanelOpen = false }

    HudFrame {
        id: frame
        anchors.centerIn: parent
        width: Math.min(430, win.width - 24)
        height: Math.min(400, win.height - 24)
        padding: 12
        isAlert: !UpdatesService.ok && !UpdatesService.checking

        MouseArea { anchors.fill: parent }

        FocusScope {
            id: content
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Ui.updatesPanelOpen = false
            Keys.onUpPressed: packages.contentY = Math.max(0, packages.contentY - 24)
            Keys.onDownPressed: packages.contentY = Math.min(
                Math.max(0, packages.contentHeight - packages.height), packages.contentY + 24)

            ColumnLayout {
                anchors.fill: parent
                spacing: 6

                PanelHeader {
                    Layout.fillWidth: true
                    eyebrow: "SYS.UPDATES"
                    alert: !UpdatesService.ok && !UpdatesService.checking
                    title: qsTr("Updates")
                    onCloseRequested: Ui.updatesPanelOpen = false
                }

                BentoLabel {
                    text: UpdatesService.checked
                          ? qsTr("Repo %1   AUR %2").arg(UpdatesService.repo).arg(UpdatesService.aur)
                          : qsTr("Repo —   AUR —")
                    color: Theme.textSecondary
                }

                BentoLabel {
                    visible: UpdatesService.checking || !UpdatesService.ok || UpdatesService.total === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: !packages.visible
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.Wrap
                    text: UpdatesService.checking ? qsTr("Checking for updates…")
                        : !UpdatesService.ok ? qsTr("[!] %1").arg(UpdatesService.error || qsTr("Update check failed"))
                        : UpdatesService.checked ? qsTr("UP TO DATE") : qsTr("Waiting for update check…")
                    color: frame.isAlert ? Theme.warning : Theme.textSecondary
                }

                ListView {
                    id: packages
                    visible: UpdatesService.ok && count > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    model: UpdatesService.list
                    clip: true
                    activeFocusOnTab: visible
                    boundsBehavior: Flickable.StopAtBounds
                    Accessible.role: Accessible.List
                    Accessible.name: qsTr("Pending package updates")

                    Keys.onUpPressed: packages.contentY = Math.max(0, packages.contentY - 24)
                    Keys.onDownPressed: packages.contentY = Math.min(
                        Math.max(0, packages.contentHeight - packages.height), packages.contentY + 24)

                    delegate: BentoLabel {
                        id: packageLine
                        required property string modelData
                        width: packages.width
                        height: Math.max(24, implicitHeight)
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: Theme.sizeMd
                        text: packageLine.modelData
                        Accessible.role: Accessible.ListItem
                    }
                }

                BentoLabel {
                    visible: packages.visible && packages.count < UpdatesService.total
                    text: qsTr("Showing %1 of %2 updates").arg(packages.count).arg(UpdatesService.total)
                    color: Theme.textSecondary
                }

                RowLayout {
                    IslandButton {
                        text: qsTr("Refresh")
                        enabled: !UpdatesService.checking && !UpdatesService.upgradePending
                        onActivated: UpdatesService.refresh()
                    }
                    IslandButton {
                        text: UpdatesService.upgradePending ? qsTr("Upgrading…") : qsTr("Upgrade")
                        enabled: !UpdatesService.checking && !UpdatesService.upgradePending
                        onActivated: UpdatesService.upgrade()
                    }
                }
                KeyHints {
                    Layout.fillWidth: true
                    hints: [{ k: "↑↓", t: qsTr("scroll") }, { k: "Tab", t: qsTr("focus") }, { k: "Esc", t: qsTr("close") }]
                }
            }
        }
    }
}
