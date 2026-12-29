import QtQuick
import Quickshell.Services.Mpris
import qs.services
import "InkMath.js" as IM

// MusicControls — the player's row of buttons and the time. It leaves with the pointer (MusicStage.awake).
Item {
    id: c
    required property var host
    readonly property var p: host.player
    readonly property bool there: p.hasPlayer
    readonly property string file: host.mpdReady ? host.mpd.currentFile : ""
    readonly property real cell: Math.max(28, Math.round(42 * host.k))
    readonly property bool busy: menu.visible    // stay while its list is open
    height: 64 * host.k
    onFileChanged: menu.follow(file)

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        x: -c.cell * 0.3                         // the first sign stands over the words' edge
        spacing: 2
        MusicButton { host: c.host; size: c.cell; anchors.verticalCenter: parent.verticalCenter; icon: "shuffle"; label: qsTr("Shuffle (S)"); checkable: true; on: c.p.shuffle; enabledState: c.there && c.p.canShuffle; onClicked: c.p.toggleShuffle() }
        MusicButton { host: c.host; size: c.cell; anchors.verticalCenter: parent.verticalCenter; icon: "prev"; label: qsTr("Previous (P)"); enabledState: c.there; onClicked: c.host.previous() }
        MusicButton { host: c.host; size: c.cell; anchors.verticalCenter: parent.verticalCenter; icon: "back"; sub: "10"; label: qsTr("Back 10 seconds"); enabledState: c.host.canSeek; onClicked: c.host.seekTo(c.host.pos - 10) }
        MusicButton { host: c.host; size: Math.round(c.cell * 1.5); glyph: 0.52; anchors.verticalCenter: parent.verticalCenter; icon: c.p.playing ? "pause" : "play"; filled: !c.p.playing; label: c.p.playing ? qsTr("Pause (Space)") : qsTr("Play (Space)"); enabledState: c.there; onClicked: c.p.togglePlay() }
        MusicButton { host: c.host; size: c.cell; anchors.verticalCenter: parent.verticalCenter; icon: "fwd"; sub: "10"; label: qsTr("Forward 10 seconds"); enabledState: c.host.canSeek; onClicked: c.host.seekTo(c.host.pos + 10) }
        MusicButton { host: c.host; size: c.cell; anchors.verticalCenter: parent.verticalCenter; icon: "next"; label: qsTr("Next (N)"); enabledState: c.there; onClicked: c.p.next() }
        MusicButton {
            host: c.host
            size: c.cell
            anchors.verticalCenter: parent.verticalCenter
            icon: c.p.loopStatus === MprisLoopState.Track ? "repeatOne" : "repeat"
            label: c.p.loopStatus === MprisLoopState.Track ? qsTr("Repeat one (R)") : c.p.loopStatus === MprisLoopState.Playlist ? qsTr("Repeat all (R)") : qsTr("Repeat off (R)")
            checkable: true
            on: c.p.loopStatus !== MprisLoopState.None
            enabledState: c.there && c.p.canLoop
            onClicked: c.p.cycleLoop()
        }
        MusicButton { host: c.host; size: c.cell; anchors.verticalCenter: parent.verticalCenter; visible: c.host.mpdReady; icon: "heart"; label: qsTr("Like (L)"); checkable: true; on: c.host.mpd.liked; filled: on; enabledState: c.file !== ""; onClicked: c.host.mpd.toggleLike() }
        MusicButton { id: add; host: c.host; size: c.cell; anchors.verticalCenter: parent.verticalCenter; visible: c.host.mpdReady; icon: c.host.addedFlash ? "check" : "plus"; label: qsTr("Add to a playlist"); enabledState: c.file !== ""; onClicked: menu.toggle(c.file) }
    }
    Text {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        text: !c.there ? "" : c.p.length > 0 ? IM.fmt(c.host.pos) + " / " + IM.fmt(c.p.length) : c.p.playing ? qsTr("Live") : ""
        color: c.host.soft
        font { family: Theme.fontMono; pixelSize: c.host.tMeta; features: { "tnum": 1 } }
    }
    AddMenu { id: menu; host: c.host; parent: c; x: c.width - width; bottom: 0 }
}
