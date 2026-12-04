pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.daybreak

// DaybreakDayColumn — the Daybreak Desk strip on a left or right edge (sandbox .day-bar.vertical): the same paper
// chassis, every group stacked in a column — launcher, stations as a numbered list, index, now playing — with the
// tools pinned to the far end (sandbox margin: auto 0 0). The sandbox forces compact + tight here, so stations show
// their numerals only and media / battery become icons. Button height shrinks (34 → 18) so the whole column fits
// a short bar; the width is the bar's thickness.
Rectangle {
    id: col
    required property var host

    readonly property int nWs: col.host.wsCount
    readonly property real inner: col.height - 10
    // fixed spacing: 3 group gaps, station gaps + padding, tool gaps + rule, and a minimum gap before the tools
    readonly property real fixed: 3 * 5 + (col.nWs - 1) + 6 + 3 + 1 + 3 * 2 + 5
    readonly property real bh: Math.max(18, Math.min(34, Math.floor((col.inner - col.fixed) / (col.nWs + 6))))
    readonly property real bw: col.width - 10
    readonly property bool fits: topCol.y + topCol.height + 5 <= tools.y + 0.5

    color: Theme.surface
    radius: 10
    border.width: 1
    border.color: Theme.hairline
    clip: true

    Column {
        id: topCol
        x: 5; y: 5
        width: col.bw
        spacing: 5

        DaybreakButton {
            width: col.bw; height: col.bh
            icon: "search"
            padX: 0; minW: 0
            accessibleName: "Open apps"
            active: Ui.launcherOpen && Ui.launcherMode === "apps"
            onActivated: col.host.toggleLauncher()
        }

        Column {
            id: stations
            width: col.bw
            topPadding: 3; bottomPadding: 3
            spacing: 1
            Accessible.role: Accessible.List
            Accessible.name: "Workspaces"
            Repeater {
                model: col.nWs
                DaybreakButton {
                    id: station
                    required property int index
                    readonly property int ws: station.index + 1
                    width: col.bw; height: col.bh
                    caption: col.host.pad2(station.ws)
                    padX: 0; minW: 0
                    active: station.ws === col.host.activeWs
                    activeFill: Theme.signal
                    activeInk: Theme.base
                    mark: col.host.occupied(station.ws)
                    accessibleName: "Workspace " + station.ws + ", " + DaybreakState.station(station.ws)
                                    + (station.active ? ", current" : "")
                    onHoveredChanged: col.host.hoverWs(station.ws, station, station.hovered)
                    onActivated: col.host.focusWs(station.ws)
                }
            }
        }

        DaybreakButton {
            width: col.bw; height: col.bh
            icon: "layers"
            padX: 0; minW: 0
            accessibleName: "Workspace index"
            active: Ui.workspaceOverviewOpen
            onActivated: col.host.toggleOverview()
        }

        DaybreakButton {
            width: col.bw; height: col.bh
            icon: "wave"
            padX: 0; minW: 0
            ink: Theme.textSecondary
            iconInk: MprisService.playing ? Theme.nominal : Theme.textSecondary
            accessibleName: "Open music player, " + MprisService.title
            active: col.host.musicActive
            onActivated: col.host.toggleMusic()
        }
    }

    Column {
        id: tools
        x: 5
        y: col.height - 5 - height
        width: col.bw
        topPadding: 3
        spacing: 2
        Rectangle { width: col.bw; height: 1; color: Theme.hairline }
        DaybreakButton {
            width: col.bw; height: col.bh
            icon: "image"
            padX: 0; minW: 0
            accessibleName: "Wallpapers"
            active: Ui.wallpaperOpen
            onActivated: col.host.toggleWallpaper()
        }
        DaybreakButton {
            width: col.bw; height: col.bh
            icon: "bell"
            padX: 0; minW: 0
            badge: col.host.unread
            accessibleName: col.host.bellName
            active: Ui.notificationsOpen
            activeInk: Theme.signal
            onActivated: col.host.toggleInbox()
        }
        DaybreakButton {
            width: col.bw; height: col.bh
            icon: "wifi"
            iconOpacity: col.host.online ? 1 : 0.42
            padX: 0; minW: 0
            accessibleName: col.host.sysName
            active: col.host.hubActive
            onActivated: col.host.toggleHub()
        }
    }
}
