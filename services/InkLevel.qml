pragma Singleton
import QtQuick
import Quickshell
import "state/StateValidator.js" as Validator

// InkLevel — how much ink the whole shell uses (layout.inkLevel, DESKTOP › BACKDROPS). "light": the big moments use half
// the grains, each a little larger. "off": every ink effect takes the plain way it already has for less motion, while other
// motion stays. The lock reads the same setting from its file (lock/LockAuth.qml).
Singleton {
    readonly property string level: Validator.enums.inkLevel.includes(ShellState.layout.inkLevel) ? ShellState.layout.inkLevel : "full"
    readonly property bool off: level === "off"
    readonly property bool light: level === "light"
    readonly property real share: light ? 0.5 : 1           // of the grains
    readonly property bool plain: Theme.reducedMotion || off
}
