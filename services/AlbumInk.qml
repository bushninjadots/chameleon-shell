pragma Singleton
import QtQuick
import Quickshell
import "media/AlbumInk.js" as A

// AlbumInk — the album cover in ink on the desktop (hud.albumInk, DESKTOP › DOCK, PET & ASH): its settings, the song it belongs to, and who has
// the bottom edge of the desktop. modules/sleeper/AlbumInkLayer.qml draws it on every screen.
Singleton {
    id: root
    readonly property var cfg: A.tidy(ShellState.hud.albumInk)
    readonly property bool on: cfg.enabled && !InkLevel.off && !ContextProfile.suspendOverlays
    readonly property bool playing: MprisService.playing
    Binding { target: MpdService; property: "coverWanted"; value: root.on }        // MPD tells no cover to other programs: ask for it
    readonly property bool instead: on && cfg.alone && playing && cover !== ""      // the figure of ash steps aside
    // between two songs a player has no cover for a moment: the last one counts until that lasts
    readonly property string given: MprisService.hasPlayer ? String(MprisService.artUrl) : ""
    property string cover: ""
    onGivenChanged: if (given) { gap.stop(); cover = given } else gap.restart()
    Timer { id: gap; interval: 1500; onTriggered: root.cover = root.given }
    readonly property string song: MprisService.hasPlayer ? MprisService.artist + "\n" + MprisService.title : ""
    property double began: Date.now()
    onSongChanged: began = Date.now()
    Component.onCompleted: cover = given

    // layers of the figure of ash that have the bottom edge; without one it is the album cover's
    property var _keepers: []
    readonly property int keepers: _keepers.length
    function keep(win, on) { const l = _keepers.filter(w => w !== win); _keepers = on ? l.concat([win]) : l }
    signal called(string screenName)                // the pointer touched the bottom edge there
}
