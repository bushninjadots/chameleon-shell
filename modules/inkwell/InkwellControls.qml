import QtQuick
import Quickshell.Services.Mpris
import qs.services
import "Inkwell.js" as I

// InkwellControls — the buttons on the body: play in the small dial, the others in one line along the neck: from the big
// dial the choices that hold and the sleep timer, then sound with its volume tube, then back and next beside the small dial.
Item {
    id: pad
    required property var host
    readonly property real rc: pad.host.rc
    readonly property real size: Math.min(38, pad.rc * I.KEYS.step)
    readonly property var tube: I.tubeAt(1)
    readonly property int loop: MprisService.loopStatus
    readonly property string sleepText: InkwellState.sleepMode === -1 ? qsTr("Song end")
        : InkwellState.sleepLeft >= 60 ? qsTr("%1 min").arg(Math.ceil(InkwellState.sleepLeft / 60)) : qsTr("%1 s").arg(Math.ceil(InkwellState.sleepLeft))
    function px(y) { return pad.host.cx + y * pad.host.hand * pad.rc }
    function py(x) { return pad.host.cy + x * pad.host.vs * pad.rc }
    // a place on the neck, in shares of the dial's radius
    component Key: InkwellButton {
        property real at: 0
        size: pad.size
        x: pad.px(at) - width / 2
        y: pad.py(I.NECK.mid) - height / 2
    }
    // a player that can't repeat or has no favourites leaves no gap in its row
    readonly property int hearts: MpdService.isMpd ? 1 : 0
    readonly property int loops: pad.hearts + (MprisService.canLoop ? 1 : 0)
    readonly property int shuffles: pad.loops + (MprisService.canShuffle ? 1 : 0)

    Key { at: I.KEYS.last - (pad.host.flip ? 0 : I.KEYS.step); icon: "prev"; solid: true; label: qsTr("Previous song"); enabled: MprisService.canPrevious; onPicked: pad.host.skip(-1) }
    Key { at: I.KEYS.last - (pad.host.flip ? I.KEYS.step : 0); icon: "next"; solid: true; label: qsTr("Next song"); enabled: MprisService.canNext; onPicked: pad.host.skip(1) }
    Key { at: I.KEYS.mute; icon: AudioService.muted ? "volMute" : "vol"; label: AudioService.muted ? qsTr("Sound is off. Turn it on") : qsTr("Mute"); onPicked: pad.host.toggleMute() }
    Key { at: I.KEYS.first; icon: "heart"; visible: MpdService.isMpd; enabled: MpdService.currentFile !== ""; on: MpdService.liked; solid: MpdService.liked; label: MpdService.liked ? qsTr("Remove from favourites") : qsTr("Add to favourites"); onPicked: pad.host.toggleLike() }
    Key {
        at: I.KEYS.first + pad.hearts * I.KEYS.step
        visible: MprisService.canLoop
        icon: pad.loop === MprisLoopState.Track ? "repeatOne" : "repeat"
        on: pad.loop !== MprisLoopState.None
        label: pad.loop === MprisLoopState.Track ? qsTr("Repeating this song") : pad.loop === MprisLoopState.Playlist ? qsTr("Repeating the list") : qsTr("Repeat is off")
        onPicked: pad.host.cycleRepeat()
    }
    Key { at: I.KEYS.first + pad.loops * I.KEYS.step; icon: "shuffle"; visible: MprisService.canShuffle; on: MprisService.shuffle; label: MprisService.shuffle ? qsTr("Shuffle is on") : qsTr("Shuffle is off"); onPicked: pad.host.toggleShuffle() }
    Key {
        id: moon
        at: I.KEYS.first + pad.shuffles * I.KEYS.step
        icon: "moon"
        enabled: MprisService.hasPlayer || InkwellState.sleeping
        on: InkwellState.sleeping
        label: InkwellState.sleeping ? qsTr("Pauses in %1. Click for the next choice").arg(InkwellState.sleepMode === -1 ? I.fmt(InkwellState.sleepLeft) : pad.sleepText) : qsTr("Sleep timer: 15 minutes, 30, an hour, or the end of this song")
        onPicked: pad.host.cycleSleep()
    }
    Text {                                                // the time left, beside the moon
        visible: InkwellState.sleeping
        x: pad.host.flip ? moon.x - width : moon.x + moon.width
        y: moon.y + (moon.height - height) / 2
        width: pad.rc * 0.3
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: pad.sleepText
        color: Theme.nominal
        font.family: Theme.font
        font.pixelSize: InkwellState.textSub
        lineHeight: 0.95
    }
    InkwellButton {
        id: play
        size: pad.rc * 0.34
        round: true
        x: pad.px(I.footAt(pad.host.slim)) - width / 2
        y: pad.py(I.FOOT.x) - height / 2
        icon: MprisService.playing ? "pause" : "play"
        solid: !MprisService.playing
        label: MprisService.playing ? qsTr("Pause") : qsTr("Play")
        enabled: MprisService.canToggle
        onPicked: pad.host.togglePlay()
        Rectangle { z: -1; anchors.fill: parent; radius: width / 2; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.8) }
    }
    MouseArea {                                           // the tube: press or drag for the volume
        x: Math.min(pad.px(pad.tube.top), pad.px(pad.tube.bottom))
        y: pad.py(I.TUBE.x) - height / 2
        width: pad.rc * (pad.tube.bottom - pad.tube.top)
        height: 28
        cursorShape: Qt.SizeHorCursor
        preventStealing: true
        function put(x) { const w = pad.rc * pad.tube.w / 2; pad.host.setVolume((x - w) / (width - 2 * w), true) }
        onPressed: mouse => { pad.host.takeFocus(); put(mouse.x) }
        onPositionChanged: mouse => put(mouse.x)
        onReleased: pad.host.ink.release(600)
        onCanceled: pad.host.ink.release(0)
    }
}
