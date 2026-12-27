pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.wallpaper

Loader {
    id: loader
    readonly property bool nativePicker: !WallpaperService.skwdActive
    active: nativePicker
    sourceComponent: inkplateComp

    onNativePickerChanged: Ui.wallpaperOpen = false

    Connections {
        target: Ui
        enabled: !loader.nativePicker
        function onWallpaperOpenChanged() {
            if (!Ui.wallpaperOpen)
                return

            const localBin = Quickshell.env("HOME") + "/.local/bin"
            Ui.wallpaperOpen = false
            if (skwd.running) {
                Quickshell.execDetached(["env", "PATH=" + localBin + ":" + Quickshell.env("PATH"), "skwd-helm", "ui", "toggle"])
            } else {
                skwd.command = ["env", "PATH=" + localBin + ":" + Quickshell.env("PATH"), "skwd-wall-v2"]
                skwd.running = true
            }
        }
    }

    Process {
        id: skwd
        onExited: code => {
            if (code === 0 || !WallpaperService.skwdActive) return
            WallpaperService.skwdUnavailable = true
            Quickshell.execDetached(["notify-send", "Wallpaper switcher", "Skwd-wall failed to open. Opening Chameleon’s picker."])
            Qt.callLater(() => { Ui.wallpaperOpen = true })
        }
    }

    Component {
        id: inkplateComp
        InkplateWindow { opened: Ui.wallpaperOpen }
    }
}
