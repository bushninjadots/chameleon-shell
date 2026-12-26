pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// AshFigure — who rises from the ash on the desktop (hud.sleeper.who, DESKTOP › DOCK, PET & ASH): "demon" is the Sleeper or a figure
// of your own (lock/SleeperFigure.qml), "cybergirl" the smoking girl (modules/sleeper/CybergirlFigure.qml). Her picture is made
// from somebody's artwork, so it is not in the repo: tools/cybergirl-install.sh puts it in the user's own files. Without it, the demon is there.
Singleton {
    id: root
    readonly property string girlFile: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/chameleon/cybergirl-figure.png"
    property bool girlInstalled: false
    readonly property var cfg: ShellState.hud.sleeper || ({})
    readonly property bool girl: cfg.who === "cybergirl" && girlInstalled
    FileView {
        path: root.girlFile + ".ok"          // written once the picture is there
        printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: root.girlInstalled = true
        onLoadFailed: root.girlInstalled = false
    }
}
