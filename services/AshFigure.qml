pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// AshFigure — who rises from the ash on the desktop (hud.sleeper.who, DESKTOP › DOCK, PET & ASH): "demon" is the Sleeper or a figure
// of your own (lock/SleeperFigure.qml), "cybergirl" the smoking girl (modules/sleeper/CybergirlFigure.qml). Her picture is read from
// the user's own files; the first start copies it there. Without it, the demon is there.
Singleton {
    id: root
    readonly property string girlFile: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/chameleon/cybergirl-figure.png"
    property bool girlInstalled: false
    readonly property var cfg: ShellState.hud.sleeper || ({})
    readonly property bool girl: cfg.who === "cybergirl" && girlInstalled
    property bool _copied: false
    FileView {
        id: mark
        path: root.girlFile + ".ok"          // written once the picture is there
        printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: root.girlInstalled = true
        onLoadFailed: { root.girlInstalled = false; if (!root._copied) { root._copied = true; copy.running = true } }
    }
    Process {
        id: copy
        command: [Quickshell.shellDir + "/tools/cybergirl-install.sh"]
        onExited: code => { if (code === 0) mark.reload() }
    }
}
