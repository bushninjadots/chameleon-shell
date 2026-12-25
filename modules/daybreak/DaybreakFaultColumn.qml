pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.daybreak

// DaybreakFaultColumn — the Faultline bar on a left or right edge (sandbox .fault-bar.vertical): still no chassis,
// three islands stacked from the top — the current workspace numeral alone (glyph and station name drop, as in the
// sandbox), the launcher with the gamepad and the radio, then the tools as a column of square cells. Every island spans the bar's thickness
// (PenBar 48..110); only they take input (DaybreakBar's mask).
Item {
    id: col
    required property var host

    readonly property Item wsHit: wsBlock
    readonly property Item launchHit: launch
    readonly property Item toolsHit: tools
    readonly property Item gamesHit: pad      // DaybreakGames opens out of it
    readonly property real cellH: 38

    Column {
        width: col.width
        spacing: 8

        Item {
            id: wsBlock
            readonly property bool lit: wsMouse.containsMouse || wsBlock.activeFocus
            width: col.width
            height: Math.max(48, num.implicitHeight + 6)
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Workspace index, workspace " + col.host.activeWs + ", " + DaybreakState.station(col.host.activeWs)
            Accessible.onPressAction: col.host.toggleOverview()
            Keys.onReturnPressed: col.host.toggleOverview()
            Keys.onEnterPressed: col.host.toggleOverview()
            Keys.onSpacePressed: col.host.toggleOverview()

            Rectangle {
                anchors.fill: parent
                color: Ui.workspaceOverviewOpen || wsBlock.lit ? Theme.elevated : "transparent"
                border.width: wsBlock.activeFocus ? 2 : 0
                border.color: Theme.text
            }
            Text {
                id: num
                anchors.centerIn: parent
                text: col.host.pad2(col.host.activeWs)
                color: Theme.signal
                font.family: Theme.fontDisplay
                // sandbox 41 px in a vertical bar; narrower bars shrink it so both digits stay inside
                font.pixelSize: Math.round(Math.min(Theme.sizeXl * 2.3, col.width * 0.6))
                font.weight: Font.Bold
                font.letterSpacing: -1
                font.features: Theme.fontFeatures
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
            MouseArea {
                id: wsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: col.host.hoverWs(col.host.activeWs, wsBlock, wsMouse.containsMouse)
                onClicked: col.host.toggleOverview()
            }
        }

        Rectangle { width: Math.max(0, col.width - 10); height: 1; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.hairline; opacity: 0.7 }

        Column {
            id: launch
            width: col.width
            DaybreakButton {
                width: col.width; height: col.cellH
                icon: "search"
                square: true
                minW: 0; padX: 0
                accessibleName: "Open apps"
                active: Ui.launcherOpen && Ui.launcherMode === "apps"
                onActivated: col.host.toggleLauncher()
            }
            DaybreakButton {
                id: pad
                visible: DaybreakState.gamepad
                width: col.width; height: col.cellH
                icon: "gamepad"
                square: true
                minW: 0
                padX: 0
                picture: col.host.gamesArt
                live: col.host.playing
                waiting: !live && GameLibrary.starting !== ""
                label: col.host.playing && col.width >= 76 ? GameLibrary.runTime : ""
                labelFamily: Theme.fontMono
                labelSize: Theme.sizeSm
                labelWeight: Font.Medium
                accessibleName: col.host.gamesName
                active: col.host.gamesOpen
                activeFill: Theme.surface   // the panel's colour: they are one shape
                onActivated: col.host.toggleGames()
                onSecondary: col.host.goToGame()
            }
            DaybreakButton {
                visible: DaybreakState.radio
                width: col.width; height: col.cellH
                icon: "radio"
                square: true
                minW: 0
                padX: 0
                live: RadioService.on
                label: RadioService.on && col.width >= 76 ? RadioService.freq : ""
                labelFamily: Theme.fontMono
                labelSize: Theme.sizeSm
                labelWeight: Font.Medium
                accessibleName: col.host.radioName
                active: Ui.radioOpen
                onActivated: col.host.toggleRadio()
                onSecondary: RadioService.toggle()
            }
        }

        Column {
            id: tools
            width: col.width
            Rectangle { width: col.width; height: 1; color: Theme.hairline }
            DaybreakButton {
                width: col.width; height: col.cellH
                icon: "image"
                square: true
                minW: 0; padX: 0
                accessibleName: "Wallpapers"
                active: Ui.wallpaperOpen
                onActivated: col.host.toggleWallpaper()
            }
            DaybreakButton {
                width: col.width; height: col.cellH
                icon: "bell"
                square: true
                minW: 0; padX: 0
                badge: col.host.unread
                accessibleName: col.host.bellName
                active: Ui.notificationsOpen
                activeFill: Theme.signal
                activeInk: Theme.base
                onActivated: col.host.toggleInbox()
            }
            DaybreakButton {
                width: col.width; height: col.cellH
                icon: "wifi"
                square: true
                minW: 0; padX: 0
                iconOpacity: col.host.online ? 1 : 0.42
                accessibleName: col.host.sysName
                active: col.host.hubActive
                onActivated: col.host.toggleHub()
            }
        }
    }
}
