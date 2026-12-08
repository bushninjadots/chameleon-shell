pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.components
import qs.modules.bento
import qs.services

PanelWindow {
    id: win

    readonly property var windows: Hypr.clients.filter(client => client?.address).sort((a, b) =>
        (a.workspace?.id ?? 0) - (b.workspace?.id ?? 0)
        || String(a.title || a.class || "").localeCompare(String(b.title || b.class || ""))
        || a.address.localeCompare(b.address))
    property string selectedAddress: ""
    readonly property int selectedIndex: {
        const index = windows.findIndex(client => client.address === selectedAddress)
        const active = windows.findIndex(client => client.address === Hypr.activeWindow?.address)
        return index >= 0 ? index : active >= 0 ? active : windows.length ? 0 : -1
    }
    property bool held: false

    function syncDemand() {
        if (held === visible) return
        held = visible
        Hypr.windowUsers += held ? 1 : -1
        if (held) Hypr.refreshWindows()
        else selectedAddress = ""
    }

    function move(step) {
        const count = windows.length
        if (count) selectedAddress = windows[(selectedIndex + step + count) % count].address
    }

    function activate(client) {
        const address = client?.address
        if (!address || !/^0x[0-9a-f]+$/i.test(address)) return
        Ui.windowSwitcherOpen = false
        const selector = "address:" + address
        Hyprland.dispatch(Hypr.lua ? "hl.dsp.focus({ window = " + JSON.stringify(selector) + " })"
                                  : "focuswindow " + selector)
    }

    visible: Ui.windowSwitcherOpen
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.62)
    WlrLayershell.namespace: "chameleon-window-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: {
        syncDemand()
        if (visible) content.forceActiveFocus()
    }
    Component.onCompleted: { syncDemand(); content.forceActiveFocus() }
    Component.onDestruction: if (held) Hypr.windowUsers -= 1

    MouseArea { anchors.fill: parent; onClicked: Ui.windowSwitcherOpen = false }

    HudFrame {
        id: frame
        anchors.centerIn: parent
        width: Math.min(430, win.width - 24)
        // size to the rows; the 410 cap stays for long lists
        height: Math.min(410, win.height - 24, Math.max(170, 76 + Math.min(win.windows.length, 12) * 30))
        padding: 12

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: content
            anchors.fill: parent
            spacing: 6
            focus: true

            Keys.onPressed: event => {
                switch (event.key) {
                case Qt.Key_Up:
                case Qt.Key_Backtab: win.move(-1); break
                case Qt.Key_Down: win.move(1); break
                case Qt.Key_Tab: win.move(event.modifiers & Qt.ShiftModifier ? -1 : 1); break
                case Qt.Key_Return:
                case Qt.Key_Enter: win.activate(win.windows[win.selectedIndex]); break
                case Qt.Key_Escape: Ui.windowSwitcherOpen = false; break
                default: return
                }
                event.accepted = true
            }

            PanelHeader {
                Layout.fillWidth: true
                eyebrow: "SYS.SWITCHER"
                title: qsTr("Window switcher")
                onCloseRequested: Ui.windowSwitcherOpen = false
            }

            BentoLabel {
                visible: !win.windows.length
                Layout.fillWidth: true
                Layout.fillHeight: true
                verticalAlignment: Text.AlignVCenter
                text: qsTr("NO WINDOWS")
                color: Theme.textSecondary
            }

            ListView {
                id: list
                visible: count > 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 2
                model: win.windows
                currentIndex: win.selectedIndex
                boundsBehavior: Flickable.StopAtBounds
                // keep keyboard selection on screen: there is no highlight component to scroll it
                onCurrentIndexChanged: if (currentIndex >= 0 && currentIndex < count) positionViewAtIndex(currentIndex, ListView.Contain)
                onCountChanged: if (selectedIndex >= 0 && selectedIndex < count) positionViewAtIndex(selectedIndex, ListView.Contain)

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === win.selectedIndex
                    readonly property bool current: modelData.address === Hypr.activeWindow?.address
                    readonly property string title: modelData.title || modelData.class || qsTr("Untitled window")

                    width: list.width
                    height: 28
                    color: selected || click.containsMouse ? Theme.elevated : Theme.surface
                    border.width: selected ? 1 : 0
                    border.color: Theme.signal

                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        spacing: 8

                        AppIcon { appId: row.modelData.class || "" }
                        BentoLabel {
                            Layout.fillWidth: true
                            text: row.title
                            font.pixelSize: Theme.sizeMd
                        }
                        BentoLabel {
                            text: qsTr("WS %1").arg(row.modelData.workspace?.id ?? "–")
                            color: Theme.textSecondary
                        }
                        BentoLabel {
                            Layout.preferredWidth: implicitWidth
                            text: qsTr("ACTIVE")
                            opacity: row.current ? 1 : 0
                            Accessible.ignored: true
                            color: Theme.nominal
                        }
                    }

                    MouseArea {
                        id: click
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.activate(row.modelData)
                    }
                    Accessible.role: Accessible.ListItem
                    Accessible.name: row.current ? qsTr("%1, workspace %2, active").arg(row.title).arg(row.modelData.workspace?.id ?? "–")
                                                 : qsTr("%1, workspace %2").arg(row.title).arg(row.modelData.workspace?.id ?? "–")
                    Accessible.selected: row.selected
                    Accessible.onPressAction: win.activate(row.modelData)
                }
            }
            KeyHints {
                Layout.fillWidth: true
                hints: [{ k: "↑↓/Tab", t: qsTr("choose") }, { k: "⏎", t: qsTr("focus") }, { k: "Esc", t: qsTr("close") }]
            }
        }
    }
}
