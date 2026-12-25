pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// AshFigure — who rises from the ash on the desktop (hud.sleeper.who, DESKTOP › DOCK, PET & ASH): "demon" is the Sleeper or a figure
// of your own (lock/SleeperFigure.qml), "cybergirl" the smoking girl (modules/sleeper/CybergirlFigure.qml). Both are made
// from somebody's artwork, so their grains are not in the repo; until hers are in place, the demon is there.
Singleton {
    id: root
    readonly property string folder: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/chameleon"
    readonly property string girlFile: folder + "/cybergirl-figure.png"
    property bool girlInstalled: false
    readonly property var cfg: ShellState.hud.sleeper || ({})
    readonly property bool girl: cfg.who === "cybergirl" && girlInstalled
    FileView {
        path: root.girlFile + ".ok"          // tools/cybergirl-install.sh writes it once the picture is there
        blockLoading: true; printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: root.girlInstalled = true
        onLoadFailed: root.girlInstalled = false
    }
}
