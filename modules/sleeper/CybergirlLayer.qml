import QtQuick
import Quickshell.Wayland
import qs.services

// CybergirlLayer — the smoking girl on the desktop, in the Sleeper's place (services/AshFigure.qml: girl). The window is as high as the
// screen because her smoke rises to the top of it.
AshLayer {
    id: win
    figure: body
    implicitHeight: screen ? screen.height : 1080
    WlrLayershell.namespace: "chameleon-cybergirl"
    reach: body.form > 0.15 ? Qt.rect(body.centreX - 480 * body.size, body.height - 860 * body.size, 900 * body.size, 860 * body.size) : Qt.rect(0, 0, 0, 0)

    CybergirlFigure {
        id: body
        width: parent.width; height: parent.height - win.floor
        file: AshFigure.girlFile
        still: Theme.reducedMotion
        stay: AshFigure.cfg.stay === true
        light: Theme.isLight
        share: InkLevel.share
        tones: AshFigure.cfg.girlThemed === true ? LockModeSync.ashTones : []
        hole: win.cover
        layer.enabled: !moving            // lying still she is one picture: whatever else makes this window draw doesn't draw every grain
    }
}
