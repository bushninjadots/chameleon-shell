pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.daybreak

// DaybreakDayRow — the Daybreak Desk strip on a top or bottom edge (sandbox .bar.day-bar): a paper chassis with
// launcher, named stations, the workspace index, now playing and the tool cluster. compact drops station names, tight
// drops the media and battery labels and tightens every button (sandbox .compact / .tight at 850 / 495 px). Every
// control fills the strip's height, so it lays out at any thickness in PenBar's 36..80 range.
Rectangle {
    id: row
    required property var host

    readonly property real px: row.host.tight ? 5 : 9
    readonly property real mw: row.host.tight ? 28 : 38

    color: Theme.surface
    radius: 10
    border.width: 1
    border.color: Theme.hairline

    RowLayout {
        anchors.fill: parent
        anchors.margins: 5
        spacing: 5

        DaybreakButton {
            Layout.fillHeight: true
            icon: "search"
            padX: row.px; minW: row.mw
            accessibleName: "Open apps"
            active: Ui.launcherOpen && Ui.launcherMode === "apps"
            onActivated: row.host.toggleLauncher()
        }

        Item {
            id: stations
            readonly property real pad: row.host.tight ? 2 : 5
            Layout.fillHeight: true
            implicitWidth: stationRow.implicitWidth + stations.pad * 2
            Accessible.role: Accessible.List
            Accessible.name: "Workspaces"
            Rectangle { width: 1; height: parent.height; color: Theme.hairline }
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.hairline }
            Row {
                id: stationRow
                x: stations.pad
                height: parent.height
                spacing: row.host.tight ? 1 : 3
                Repeater {
                    model: row.host.wsCount
                    DaybreakButton {
                        id: station
                        required property int index
                        readonly property int ws: station.index + 1
                        height: stationRow.height
                        caption: row.host.pad2(station.ws)
                        label: row.host.compact ? "" : DaybreakState.station(station.ws)
                        padX: row.px
                        minW: row.host.tight ? 24 : 37
                        active: station.ws === row.host.activeWs
                        activeFill: Theme.signal
                        activeInk: Theme.base
                        mark: row.host.occupied(station.ws)
                        onHoveredChanged: row.host.hoverWs(station.ws, station, station.hovered)
                        accessibleName: "Workspace " + station.ws + ", " + DaybreakState.station(station.ws)
                                        + (station.active ? ", current" : "")
                        onActivated: row.host.focusWs(station.ws)
                    }
                }
            }
        }

        DaybreakButton {
            Layout.fillHeight: true
            icon: "layers"
            padX: row.px; minW: row.mw
            accessibleName: "Workspace index"
            active: Ui.workspaceOverviewOpen
            onActivated: row.host.toggleOverview()
        }

        Item { visible: !row.host.tight; Layout.fillWidth: true; Layout.fillHeight: true }

        DaybreakButton {
            Layout.fillHeight: true
            Layout.fillWidth: !row.host.tight
            Layout.maximumWidth: implicitWidth
            Layout.minimumWidth: row.mw
            icon: "wave"
            label: row.host.tight ? "" : MprisService.title
            padX: row.px; minW: row.mw
            ink: Theme.textSecondary
            iconInk: MprisService.playing ? Theme.nominal : Theme.textSecondary
            accessibleName: "Open music player, " + MprisService.title
            active: row.host.musicActive
            onActivated: row.host.toggleMusic()
        }

        Item { visible: row.host.tight; Layout.fillWidth: true; Layout.fillHeight: true }

        Item {
            Layout.fillHeight: true
            implicitWidth: tools.implicitWidth + 3
            Rectangle { width: 1; height: parent.height; color: Theme.hairline }
            Row {
                id: tools
                x: 3
                height: parent.height
                spacing: 2
                DaybreakButton {
                    height: tools.height
                    icon: "image"
                    padX: row.px; minW: row.mw
                    accessibleName: "Wallpapers"
                    active: Ui.wallpaperOpen
                    onActivated: row.host.toggleWallpaper()
                }
                DaybreakButton {
                    height: tools.height
                    icon: "bell"
                    padX: row.px; minW: row.mw
                    badge: row.host.unread
                    accessibleName: row.host.bellName
                    active: Ui.notificationsOpen
                    activeInk: Theme.signal
                    onActivated: row.host.toggleInbox()
                }
                DaybreakButton {
                    height: tools.height
                    icon: "wifi"
                    label: row.host.tight ? "" : row.host.sysLabel
                    labelFamily: Theme.fontMono
                    labelSize: Theme.sizeMd
                    labelWeight: Font.Medium
                    iconOpacity: row.host.online ? 1 : 0.42
                    padX: row.px; minW: row.mw
                    accessibleName: row.host.sysName
                    active: row.host.hubActive
                    onActivated: row.host.toggleHub()
                }
            }
        }
    }
}
