import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.components
import "Inkwell.js" as I

// InkwellLine — the slim line that slides out of the small cover while it is pointed at. It shows one thing at a time:
//   now:  the song, back, play, next and three dots.   more: what the dots hold.   vol: the volume.
Item {
    id: line
    required property var host
    readonly property real e: I.smooth(0, 1, line.host.hov)
    readonly property bool mirrored: line.host.hand < 0             // the cover is at its right end
    readonly property real full: line.host.r + line.host.lay.lw
    readonly property int loop: MprisService.loopStatus
    readonly property string mode: line.host.mode
    readonly property bool grabbing: slider.pressed
    readonly property string sleepText: InkwellState.sleepMode === -1 ? qsTr("Song end")
        : InkwellState.sleepLeft >= 60 ? qsTr("%1 min").arg(Math.ceil(InkwellState.sleepLeft / 60)) : qsTr("%1 s").arg(Math.ceil(InkwellState.sleepLeft))
    width: Math.max(I.LINE_H, line.host.r + line.host.lay.lw * line.e)
    height: I.LINE_H
    x: line.mirrored ? line.host.lay.x - width : line.host.lay.x
    y: line.host.lay.y - height / 2
    clip: true
    opacity: Math.min(1, line.host.hov * 2)
    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: line.mirrored ? 0 : -height / 2          // the round end lies under the cover
        anchors.rightMargin: line.mirrored ? -height / 2 : 0
        radius: height / 2
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
        border.width: 1.5
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.28)
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }      // nothing behind it takes a click
    Item {
        id: inside
        width: line.host.lay.lw - (line.mirrored ? 28 : 18)
        height: parent.height
        x: (line.mirrored ? line.width - line.full + 18 : line.host.r + 14) + (1 - line.e) * (line.mirrored ? 26 : -26)
        opacity: I.smooth(0.45, 1, line.host.hov) * line.host.fade
        enabled: line.host.want

        Item {
            anchors.fill: parent
            visible: line.mode === "now"
            Column {
                anchors { left: parent.left; right: keys.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                InkwellWords { text: MprisService.hasPlayer ? MprisService.title : InkwellState.lostName !== "" ? qsTr("[!] %1 closed").arg(InkwellState.lostName) : qsTr("Nothing is playing"); color: !MprisService.hasPlayer && InkwellState.lostName !== "" ? Theme.warning : Theme.text }
                InkwellWords { visible: text !== ""; text: MprisService.hasPlayer ? MprisService.artist : qsTr("Click the cover for the lists"); color: Theme.textSecondary; font.pixelSize: InkwellState.textSub }
            }
            Row {
                id: keys
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                InkwellButton { size: 40; icon: "prev"; label: qsTr("Previous song"); visible: MprisService.hasPlayer; enabled: MprisService.canPrevious; onPicked: line.host.skip(-1) }
                InkwellButton { size: 40; icon: MprisService.playing ? "pause" : "play"; label: MprisService.playing ? qsTr("Pause") : qsTr("Play"); visible: MprisService.hasPlayer; enabled: MprisService.canToggle; onPicked: line.host.togglePlay() }
                InkwellButton { size: 40; icon: "next"; label: qsTr("Next song"); visible: MprisService.hasPlayer; enabled: MprisService.canNext; onPicked: line.host.skip(1) }
                InkwellButton { size: 40; icon: "visuals"; label: qsTr("Visualiser screen"); visible: MprisService.hasPlayer; onPicked: line.host.openVisuals() }
                InkwellButton { size: 40; icon: "dots"; label: qsTr("Volume, lists and more"); onPicked: line.host.setMode("more") }
            }
        }
        Item {
            anchors.fill: parent
            visible: line.mode === "more"
            InkwellButton { id: back; x: -8; anchors.verticalCenter: parent.verticalCenter; size: 36; icon: "chevron"; turn: 90; label: qsTr("Back"); onPicked: line.host.setMode("now") }
            Row {
                id: tools
                // a player that can't repeat or has no favourites leaves no gap
                readonly property int shown: 4 + (MpdService.isMpd ? 2 : 0) + (MprisService.canLoop ? 1 : 0) + (MprisService.canShuffle ? 1 : 0) - 1
                readonly property real cell: Math.min(64, (parent.width - 32) / Math.max(1, tools.shown))
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                InkwellButton { size: 40; width: tools.cell; icon: AudioService.muted ? "volMute" : "vol"; label: qsTr("Volume"); onPicked: line.host.setMode("vol") }
                InkwellButton { size: 40; width: tools.cell; icon: "heart"; visible: MpdService.isMpd; enabled: MpdService.currentFile !== ""; on: MpdService.liked; solid: MpdService.liked; label: MpdService.liked ? qsTr("Remove from favourites") : qsTr("Add to favourites"); onPicked: line.host.toggleLike() }
                InkwellButton {
                    size: 40; width: tools.cell
                    icon: line.loop === MprisLoopState.Track ? "repeatOne" : "repeat"
                    visible: MprisService.canLoop
                    on: line.loop !== MprisLoopState.None
                    label: line.loop === MprisLoopState.Track ? qsTr("Repeating this song") : line.loop === MprisLoopState.Playlist ? qsTr("Repeating the list") : qsTr("Repeat is off")
                    onPicked: line.host.cycleRepeat()
                }
                InkwellButton { size: 40; width: tools.cell; icon: "shuffle"; visible: MprisService.canShuffle; on: MprisService.shuffle; label: MprisService.shuffle ? qsTr("Shuffle is on") : qsTr("Shuffle is off"); onPicked: line.host.toggleShuffle() }
                InkwellButton {
                    size: 40; width: tools.cell
                    icon: "moon"
                    enabled: MprisService.hasPlayer || InkwellState.sleeping
                    on: InkwellState.sleeping
                    under: InkwellState.sleeping ? line.sleepText : ""
                    label: InkwellState.sleeping ? qsTr("Pauses in %1. Click for the next choice").arg(InkwellState.sleepMode === -1 ? I.fmt(InkwellState.sleepLeft) : line.sleepText) : qsTr("Sleep timer: 15 minutes, 30, an hour, or the end of this song")
                    onPicked: line.host.cycleSleep()
                }
                InkwellButton { size: 40; width: tools.cell; icon: "list"; label: qsTr("Lists"); onPicked: line.host.openLists(false) }
                InkwellButton { size: 40; width: tools.cell; icon: "lens"; visible: MpdService.isMpd; label: qsTr("Find a song"); onPicked: line.host.openLists(true) }
            }
        }
        Item {
            anchors.fill: parent
            visible: line.mode === "vol"
            InkwellButton { id: backVol; x: -8; anchors.verticalCenter: parent.verticalCenter; size: 36; icon: "chevron"; turn: 90; label: qsTr("Back"); onPicked: line.host.setMode("more") }
            InkwellButton { id: mute; anchors { left: backVol.right; verticalCenter: parent.verticalCenter } size: 40; icon: AudioService.muted ? "volMute" : "vol"; label: AudioService.muted ? qsTr("Sound is off. Turn it on") : qsTr("Mute"); onPicked: line.host.toggleMute() }
            InkwellSlider { id: slider; anchors { left: mute.right; right: percent.left; verticalCenter: parent.verticalCenter; leftMargin: 6 } value: AudioService.muted ? 0 : AudioService.volume; onMoved: v => line.host.setVolume(v, true) }
            InkwellWords { id: percent; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } width: 46; horizontalAlignment: Text.AlignRight; text: Math.round(slider.value * 100) + "%"; color: Theme.textSecondary; font.features: Theme.fontFeatures }
        }
    }
}
