import QtQuick
import Quickshell.Services.Mpris
import qs.services
import "Inkwell.js" as I

// InkwellControls — the buttons on the body: play in the small dial at the foot, back and next above it, the choices that
// hold, sound and the sleep timer up the neck's two sides, and the volume tube between them.
Item {
    id: pad
    required property var host
    readonly property real rc: pad.host.rc
    readonly property real size: Math.min(38, pad.rc * I.NECK.step)
    readonly property int loop: MprisService.loopStatus
    readonly property string sleepText: InkwellState.sleepMode === -1 ? qsTr("End of song")
        : InkwellState.sleepLeft >= 60 ? qsTr("%1 min").arg(Math.ceil(InkwellState.sleepLeft / 60)) : qsTr("%1 s").arg(Math.ceil(InkwellState.sleepLeft))
    function px(x) { return pad.host.cx + x * pad.host.hand * pad.rc }
    function py(y) { return pad.host.cy + y * pad.rc }
    // a column fills from the bottom, so a player that can't shuffle or repeat leaves no gap in it
    component Side: Column {
        id: side
        property real at: 0
        spacing: pad.rc * I.NECK.step - pad.size
        x: pad.px(side.at) - side.width / 2
        y: pad.py(I.NECK.last) + pad.size / 2 - side.height
    }

    Side {
        at: I.NECK.colL
        InkwellButton { size: pad.size; icon: "shuffle"; visible: MprisService.canShuffle; on: MprisService.shuffle; label: MprisService.shuffle ? qsTr("Shuffle is on") : qsTr("Shuffle is off"); onPicked: pad.host.toggleShuffle() }
        InkwellButton {
            size: pad.size
            visible: MprisService.canLoop
            icon: pad.loop === MprisLoopState.Track ? "repeatOne" : "repeat"
            on: pad.loop !== MprisLoopState.None
            label: pad.loop === MprisLoopState.Track ? qsTr("Repeating this song") : pad.loop === MprisLoopState.Playlist ? qsTr("Repeating the list") : qsTr("Repeat is off")
            onPicked: pad.host.cycleRepeat()
        }
        InkwellButton { size: pad.size; icon: "heart"; visible: MpdService.isMpd; enabled: MpdService.currentFile !== ""; on: MpdService.liked; solid: MpdService.liked; label: MpdService.liked ? qsTr("Remove from favourites") : qsTr("Add to favourites"); onPicked: pad.host.toggleLike() }
        InkwellButton { size: pad.size; icon: "prev"; solid: true; label: qsTr("Previous song"); enabled: MprisService.canPrevious; onPicked: pad.host.skip(-1) }
    }
    Side {
        at: I.NECK.colR
        Item {                                            // the time left, over the moon: on top, so no button moves when it comes
            visible: InkwellState.sleeping
            width: pad.size
            height: pad.size
            Text {
                anchors.centerIn: parent
                width: pad.rc * 0.42
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
                text: pad.sleepText
                color: Theme.nominal
                font.family: Theme.font
                font.pixelSize: InkwellState.textSub
            }
        }
        InkwellButton {
            size: pad.size
            icon: "moon"
            enabled: MprisService.hasPlayer || InkwellState.sleeping
            on: InkwellState.sleeping
            label: InkwellState.sleeping ? qsTr("Pauses in %1. Click for the next choice").arg(InkwellState.sleepMode === -1 ? I.fmt(InkwellState.sleepLeft) : pad.sleepText) : qsTr("Sleep timer: 15 minutes, 30, an hour, or the end of this song")
            onPicked: pad.host.cycleSleep()
        }
        InkwellButton { size: pad.size; icon: AudioService.muted ? "volMute" : "vol"; label: AudioService.muted ? qsTr("Sound is off. Turn it on") : qsTr("Mute"); onPicked: pad.host.toggleMute() }
        InkwellButton { size: pad.size; icon: "next"; solid: true; label: qsTr("Next song"); enabled: MprisService.canNext; onPicked: pad.host.skip(1) }
    }
    InkwellButton {
        id: play
        size: pad.rc * 0.34
        round: true
        x: pad.px(I.FOOT.x) - width / 2
        y: pad.py(I.FOOT.y) - height / 2
        icon: MprisService.playing ? "pause" : "play"
        solid: !MprisService.playing
        label: MprisService.playing ? qsTr("Pause") : qsTr("Play")
        enabled: MprisService.canToggle
        onPicked: pad.host.togglePlay()
        Rectangle { z: -1; anchors.fill: parent; radius: width / 2; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.8) }
    }
    MouseArea {                                           // the tube: press or drag for the volume
        x: pad.px(I.TUBE.x) - width / 2
        y: pad.py(I.TUBE.top)
        width: Math.max(24, pad.rc * I.TUBE.w)
        height: pad.rc * (I.TUBE.bottom - I.TUBE.top)
        cursorShape: Qt.SizeVerCursor
        preventStealing: true
        function put(y) { const w = pad.rc * I.TUBE.w / 2; pad.host.setVolume(1 - (y - w) / (height - 2 * w), true) }
        onPressed: mouse => { pad.host.takeFocus(); put(mouse.y) }
        onPositionChanged: mouse => put(mouse.y)
        onReleased: pad.host.ink.release(600)
        onCanceled: pad.host.ink.release(0)
    }
}
