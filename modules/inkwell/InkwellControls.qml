import QtQuick
import Quickshell.Services.Mpris
import qs.services
import "Inkwell.js" as I

// InkwellControls — the bottom row: back, play, next, the choices that hold, sound, the sleep timer.
Row {
    id: row
    required property var host
    spacing: 2
    readonly property bool tight: row.width < 420
    readonly property int loop: MprisService.loopStatus
    readonly property string sleepText: InkwellState.sleepMode === -1 ? qsTr("End of song")
        : InkwellState.sleepLeft >= 60 ? qsTr("%1 min").arg(Math.ceil(InkwellState.sleepLeft / 60)) : qsTr("%1 s").arg(Math.ceil(InkwellState.sleepLeft))

    InkwellButton { icon: "prev"; solid: true; label: qsTr("Previous song"); enabled: MprisService.canPrevious; onPicked: row.host.skip(-1) }
    InkwellButton { icon: MprisService.playing ? "pause" : "play"; solid: !MprisService.playing; big: true; label: MprisService.playing ? qsTr("Pause") : qsTr("Play"); enabled: MprisService.canToggle; onPicked: row.host.togglePlay() }
    InkwellButton { icon: "next"; solid: true; label: qsTr("Next song"); enabled: MprisService.canNext; onPicked: row.host.skip(1) }
    Item { width: row.tight ? 2 : 14; height: 1 }
    InkwellButton { icon: "shuffle"; visible: MprisService.canShuffle; on: MprisService.shuffle; label: MprisService.shuffle ? qsTr("Shuffle is on") : qsTr("Shuffle is off"); onPicked: row.host.toggleShuffle() }
    InkwellButton {
        visible: MprisService.canLoop
        icon: row.loop === MprisLoopState.Track ? "repeatOne" : "repeat"
        on: row.loop !== MprisLoopState.None
        label: row.loop === MprisLoopState.Track ? qsTr("Repeating this song") : row.loop === MprisLoopState.Playlist ? qsTr("Repeating the list") : qsTr("Repeat is off")
        onPicked: row.host.cycleRepeat()
    }
    InkwellButton { icon: "heart"; visible: MpdService.isMpd; enabled: MpdService.currentFile !== ""; on: MpdService.liked; solid: MpdService.liked; label: MpdService.liked ? qsTr("Remove from favourites") : qsTr("Add to favourites"); onPicked: row.host.toggleLike() }
    Item { width: row.tight ? 2 : 14; height: 1 }
    InkwellButton { icon: AudioService.muted ? "volMute" : "vol"; label: AudioService.muted ? qsTr("Sound is off. Turn it on") : qsTr("Mute"); onPicked: row.host.toggleMute() }
    InkwellButton {
        icon: "moon"
        enabled: MprisService.hasPlayer || InkwellState.sleeping
        on: InkwellState.sleeping
        mark: InkwellState.sleeping && !row.tight ? row.sleepText : ""
        label: InkwellState.sleeping ? qsTr("Pauses in %1. Click for the next choice").arg(InkwellState.sleepMode === -1 ? I.fmt(InkwellState.sleepLeft) : row.sleepText) : qsTr("Sleep timer: 15 minutes, 30, an hour, or the end of this song")
        onPicked: row.host.cycleSleep()
    }
}
