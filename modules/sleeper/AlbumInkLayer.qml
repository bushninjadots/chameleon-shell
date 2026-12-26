import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components
import "../inkwell"

// AlbumInkLayer — the cover of the song that plays, in ink on the desktop (services/AlbumInk.qml). The pointer loosens it; pressed
// and dragged it moves, and stays where it is put. As high as the screen because it may lie anywhere.
AshLayer {
    id: win
    figure: body
    guest: true
    edged: AlbumInk.cfg.stay === "while" || AlbumInk.cfg.stay === "call"
    implicitHeight: screen ? screen.height : 1080
    WlrLayershell.namespace: "chameleon-album-ink"
    reach: body.form > 0.15 ? body.zone : Qt.rect(0, 0, 0, 0)

    UsersDemand { service: MprisService; active: AlbumInk.cfg.stay === "wear" }        // a player tells its place in the song only when asked
    MusicBands { id: bands; wanted: AlbumInk.cfg.beat && body.up && !body.buried; output: win.screen ? win.screen.name : "" }
    Connections {
        target: AlbumInk
        function onCalled(name) { if (win.edged && win.screen && name === win.screen.name) body.disturb() }
    }

    AlbumInkFigure {
        id: body
        width: parent.width; height: parent.height - win.floor
        look: AlbumInk.cfg
        cover: AlbumInk.cover
        playing: AlbumInk.playing
        began: AlbumInk.began
        progress: MprisService.progress
        level: bands.wanted && bands.bands && bands.amount > 0 ? (bands.bands[0] + bands.bands[1] + bands.bands[2]) / 3 : 0
        still: Theme.reducedMotion
        buried: (Hyprland.monitorFor(win.screen)?.activeWorkspace?.toplevels?.values ?? []).some(t => t.lastIpcObject?.floating !== true)      // as InkwellWindow
        share: InkLevel.share
        tones: AlbumInk.cfg.themed ? LockModeSync.ashTones : []
        hole: win.cover
        layer.enabled: !moving            // lying still it is one picture: whatever else makes this window draw doesn't draw every grain
    }
    ChamLabel {
        visible: AlbumInk.cfg.named && opacity > 0
        opacity: body.up ? Math.max(0, (body.form - 0.8) * 5) : 0
        x: Math.round(body.centreX - width / 2); y: Math.round(Math.min(body.height - height - 8, body.centreY + body.side * 0.54))
        width: Math.min(implicitWidth, win.width * 0.5)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: MprisService.artist ? MprisService.title + "\n" + MprisService.artist : MprisService.title
        textFormat: Text.PlainText
        color: Theme.text
        font.pixelSize: InkwellState.textMain
        style: Text.Outline; styleColor: Qt.alpha(Theme.base, 0.7)
    }
    MouseArea {
        id: hand
        property point from
        x: body.zone.x; y: body.zone.y; width: body.zone.width; height: body.zone.height
        enabled: body.form > 0.5
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onPressed: e => { const p = mapToItem(body, e.x, e.y); from = Qt.point(p.x - body.centreX, p.y - body.centreY) }
        onPositionChanged: e => { if (!pressed) return; const p = mapToItem(body, e.x, e.y); body.spot = Qt.point((p.x - from.x) / body.width, (p.y - from.y) / body.height) }
        onReleased: {
            const x = body.centreX / body.width, y = body.centreY / body.height
            if (Math.abs(x - AlbumInk.cfg.x) + Math.abs(y - AlbumInk.cfg.y) < 0.002) return
            ShellState.set("hud", "albumInk.x", x); ShellState.set("hud", "albumInk.y", y)
            body.spot = Qt.binding(() => Qt.point(AlbumInk.cfg.x, AlbumInk.cfg.y))
        }
    }
}
