pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.daybreak

// DaybreakFaultRow — the Faultline split-corner bar on a top or bottom edge (sandbox .fault-bar): no chassis. Left,
// the current workspace as a big display numeral with its station name (opens the full-screen index; hover peeks
// it); right, the launcher with the gamepad and the radio and the tool cluster behind hairline rules. Only these three islands take input
// (DaybreakBar's mask). The numeral scales with the thickness (PenBar 48..110); on a bottom bar the islands hang
// from the bottom edge and the rule under the numeral moves above it.
Item {
    id: row
    required property var host

    readonly property Item wsHit: wsBlock
    readonly property Item launchHit: launch
    readonly property Item toolsHit: tools
    readonly property Item gamesHit: pad      // DaybreakGames opens out of it
    readonly property bool flip: row.host.atBottom
    readonly property real islandH: row.host.islandH

    Item {
        id: wsBlock
        readonly property bool lit: wsMouse.containsMouse || wsBlock.activeFocus
        width: num.implicitWidth + 13 + Math.max(name.implicitWidth, 18) + 15
        height: row.height
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: "Workspace index, workspace " + row.host.activeWs + ", " + DaybreakState.station(row.host.activeWs)
        Accessible.onPressAction: row.host.toggleOverview()
        Keys.onReturnPressed: row.host.toggleOverview()
        Keys.onEnterPressed: row.host.toggleOverview()
        Keys.onSpacePressed: row.host.toggleOverview()

        Rectangle {
            anchors.fill: parent
            color: Ui.workspaceOverviewOpen || wsBlock.lit ? Theme.elevated : "transparent"
            border.width: wsBlock.activeFocus ? 2 : 0
            border.color: Theme.text
        }
        Text {
            id: num
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -1
            text: row.host.pad2(row.host.activeWs)
            color: Theme.signal
            font.family: Theme.fontDisplay
            // sandbox 57 px display numeral at the default 76 px thickness, scaled with the bar
            font.pixelSize: Math.round(Math.min(Theme.sizeXl * 3.6, row.height * 0.75))
            font.weight: Font.Bold
            font.letterSpacing: -1.5
            font.features: Theme.fontFeatures
        }
        DaybreakIcon {
            x: num.width + 13
            y: wsBlock.height / 2 - height - 3
            name: "layers"
            color: Theme.textSecondary
        }
        Text {
            id: name
            x: num.width + 13
            y: wsBlock.height / 2 + 3
            text: DaybreakState.station(row.host.activeWs)
            color: Theme.text
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeLg
            font.weight: Font.Medium
        }
        Rectangle { y: row.flip ? 0 : parent.height - 1; width: parent.width; height: 1; color: Theme.hairline }
        MouseArea {
            id: wsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: row.host.hoverWs(row.host.activeWs, wsBlock, wsMouse.containsMouse)
            onClicked: row.host.toggleOverview()
        }
    }

    Row {
        anchors.right: parent.right
        y: row.flip ? row.height - row.islandH : 0
        spacing: 8

        Row {   // what starts something: apps, and your games
            id: launch
            height: row.islandH
            DaybreakButton {
                height: parent.height
                icon: "search"
                square: true
                minW: 39
                padX: 12
                accessibleName: "Open apps"
                active: Ui.launcherOpen && Ui.launcherMode === "apps"
                onActivated: row.host.toggleLauncher()
                Rectangle { width: 1; height: parent.height; color: Theme.hairline }
            }
            DaybreakButton {
                id: pad
                visible: DaybreakState.gamepad
                height: parent.height
                icon: "gamepad"
                square: true
                minW: 39
                padX: 12
                picture: row.host.gamesArt
                live: row.host.playing
                waiting: !live && GameLibrary.starting !== ""
                label: row.host.playing && !row.host.tight ? GameLibrary.runTime : ""
                labelFamily: Theme.fontMono
                labelSize: Theme.sizeMd
                labelWeight: Font.Medium
                accessibleName: row.host.gamesName
                active: row.host.gamesOpen
                activeFill: Theme.surface   // the panel's colour: they are one shape
                onActivated: row.host.toggleGames()
                onSecondary: row.host.goToGame()
            }
            DaybreakButton {
                visible: DaybreakState.radio
                height: parent.height
                icon: "radio"
                square: true
                minW: 39
                padX: 12
                live: RadioService.on
                label: RadioService.on && !row.host.tight ? RadioService.freq : ""
                labelFamily: Theme.fontMono
                labelSize: Theme.sizeMd
                labelWeight: Font.Medium
                accessibleName: row.host.radioName
                active: Ui.radioOpen
                onActivated: row.host.toggleRadio()
                onSecondary: RadioService.toggle()
            }
        }

        Item {
            id: tools
            width: toolRow.implicitWidth + 1
            height: row.islandH
            Rectangle { width: 1; height: parent.height; color: Theme.hairline }
            Row {
                id: toolRow
                x: 1
                height: parent.height
                DaybreakButton {
                    height: toolRow.height
                    icon: "image"
                    square: true
                    accessibleName: "Wallpapers"
                    active: Ui.wallpaperOpen
                    onActivated: row.host.toggleWallpaper()
                }
                DaybreakButton {
                    height: toolRow.height
                    icon: "bell"
                    square: true
                    badge: row.host.unread
                    accessibleName: row.host.bellName
                    active: Ui.notificationsOpen
                    activeFill: Theme.signal
                    activeInk: Theme.base
                    onActivated: row.host.toggleInbox()
                }
                DaybreakButton {
                    height: toolRow.height
                    icon: "wifi"
                    square: true
                    label: row.host.tight ? "" : row.host.sysLabel
                    labelFamily: Theme.fontMono
                    labelSize: Theme.sizeMd
                    labelWeight: Font.Medium
                    iconOpacity: row.host.online ? 1 : 0.42
                    accessibleName: row.host.sysName
                    active: row.host.hubActive
                    onActivated: row.host.toggleHub()
                }
            }
        }
    }
}
