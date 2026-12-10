pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento

// WorkspacesCard — focused-monitor workspace overview: one tile per workspace, the apps on it drawn with the
// same real .desktop icons as the pinned bar module. Click a tile to switch workspace.
ColumnLayout {
    id: root
    required property var panel

    spacing: 5

    readonly property var monitor: Hyprland.focusedMonitor
    readonly property int activeId: {
        const m = Hyprland.focusedMonitor
        if (m && m.activeWorkspace) return m.activeWorkspace.id
        return Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    }
    readonly property var clients: Hypr.clients || []
    readonly property var wsList: {
        const all = (Hyprland.workspaces.values || []).filter(w => w && w.id > 0)
        const mon = Hyprland.focusedMonitor
        const mid = mon ? mon.id : -1
        const onMon = mid < 0 ? all : all.filter(w => {
            const wid = w.monitor && typeof w.monitor === "object" ? w.monitor.id : w.monitor
            return wid === undefined || wid === mid
        })
        const list = (onMon.length ? onMon : all).slice().sort((a, b) => a.id - b.id)
        if (!list.length) return [1, 2, 3, 4].map(id => ({ id: id, name: String(id) }))
        return list.slice(0, 8)
    }

    // Hypr.clients is demand-driven; hold the window feed only while this card is on screen.
    property bool _held: false
    function _hold(on) {
        if (on === _held) return
        _held = on
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (on ? 1 : -1))
        if (on) Hypr.refreshWindows()
    }
    onVisibleChanged: _hold(visible)
    Component.onCompleted: _hold(visible)
    Component.onDestruction: _hold(false)

    // unique apps on one workspace: one icon per application, not one per window
    function appsOn(id) {
        const seen = ({})
        const out = []
        for (const c of root.clients) {
            const ws = c && c.workspace ? c.workspace.id : -1
            if (ws !== id) continue
            const e = AppCatalog.entryForClass(c.class)
            const key = e ? e.id : ("class:" + (c.class || "?"))
            if (seen[key]) continue
            seen[key] = true
            out.push({ id: e ? e.id : "", entry: e, cls: c.class || "" })
        }
        return out
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spaceSm
        BentoLabel { text: qsTr("WORKSPACES"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
        Item { Layout.fillWidth: true }
        BentoLabel {
            text: root.wsList.length + " · " + (root.monitor ? String(root.monitor.name || "") : "—")
            font.pixelSize: Theme.sizeXs
            color: Theme.muted
        }
    }

    Flickable {
        Layout.fillWidth: true
        Layout.preferredHeight: 54
        contentWidth: row.implicitWidth
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick

        Row {
            id: row
            spacing: Theme.spaceSm

            Repeater {
                model: root.wsList

                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property int wsId: modelData.id
                    readonly property var apps: root.appsOn(tile.wsId)
                    readonly property bool active: tile.wsId === root.activeId

                    width: 72
                    height: 52
                    radius: Theme.radiusSm
                    color: tile.active ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12)
                                       : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35)
                    border.width: 1
                    border.color: tile.active ? Theme.signal : Theme.hairline
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Workspace ") + tile.wsId + (tile.active ? qsTr(", active") : "")
                                     + qsTr(", ") + tile.apps.length + qsTr(" apps")
                    Accessible.onPressAction: Hypr.focusWorkspace(tile.wsId)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            BentoLabel {
                                text: String(tile.wsId).padStart(2, "0")
                                font.pixelSize: Theme.sizeMd
                                color: tile.active ? Theme.signalInk : Theme.text
                            }
                            Item { Layout.fillWidth: true }
                            BentoLabel {
                                visible: tile.apps.length > 0
                                text: tile.apps.length
                                font.pixelSize: Theme.sizeXs
                                color: Theme.textSecondary
                            }
                        }

                        Row {
                            spacing: Theme.spaceXxs
                            Repeater {
                                model: tile.apps.slice(0, 4)
                                AppIcon {
                                    required property var modelData
                                    appId: modelData.id
                                    entry: modelData.entry
                                    size: 13
                                }
                            }
                            BentoLabel {
                                visible: tile.apps.length > 4
                                text: "+" + (tile.apps.length - 4)
                                font.pixelSize: Theme.sizeXs
                                color: Theme.textSecondary
                            }
                        }

                        BentoLabel {
                            visible: tile.apps.length === 0
                            text: qsTr("EMPTY")
                            font.pixelSize: Theme.sizeXs
                            color: Theme.muted
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hypr.focusWorkspace(tile.wsId)
                    }
                }
            }
        }
    }
}
