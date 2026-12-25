pragma Singleton
import QtQuick
import Quickshell

// AshFigure — who rises from the ash on the desktop (hud.sleeper.who, DESKTOP › DOCK, PET & ASH): "demon" is the Sleeper or a figure
// of your own (lock/SleeperFigure.qml), "cybergirl" the smoking girl (modules/sleeper/CybergirlFigure.qml), who comes with the shell.
Singleton {
    readonly property string girlFile: Quickshell.shellDir + "/modules/sleeper/cybergirl-figure.png"
    readonly property var cfg: ShellState.hud.sleeper || ({})
    readonly property bool girl: cfg.who === "cybergirl"
}
