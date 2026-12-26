import QtQuick
import Quickshell.Wayland
import qs.services
import "../../lock"

// SleeperLayer — the Sleeper on the desktop, behind every window: ash that rises from the bottom edge and gathers into a horned figure
// when the pointer comes there. Where the pointer passes through him his grains drift off; left alone he sinks back and
// nothing is drawn. The figure is lock/SleeperFigure.qml, shared with the lock screen.
AshLayer {
    id: win
    figure: body
    implicitHeight: Math.round((screen ? screen.height : 1080) * 0.78)
    visible: body.installed
    WlrLayershell.namespace: "chameleon-sleeper"
    reach: body.pose.form > 0.15 && !aside ? Qt.rect(body.centreX - body.size, body.centreY - body.size * 0.62, body.size * 2, body.size * 1.2) : Qt.rect(0, 0, 0, 0)

    SleeperFigure {
        id: body
        width: parent.width; height: parent.height - win.floor
        still: Theme.reducedMotion
        share: InkLevel.share
        tones: LockModeSync.sleeperTones  // the wallpaper's colours, the same on the lock screen
        hole: win.cover
        layer.enabled: !moving            // lying still he is one picture: whatever else makes this window draw doesn't draw every grain
        size: Math.min((win.screen ? win.screen.height : 1080) * 0.22, width * 0.27)
        centreX: width > height * 1.2 ? width * 0.68 : width / 2
    }
}
