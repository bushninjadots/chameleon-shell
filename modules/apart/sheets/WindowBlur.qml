import QtQuick
import Quickshell.Widgets
import qs.services

// WindowBlur — the wallpaper as Hyprland blurs it behind a see-through window: a very small copy of it, drawn large. `at` is the window's
// place on the screen. A wallpaper the shell draws itself has no copy, so nothing is blurred here then.
Item {
    id: root
    required property point at
    required property size screenSize
    property real rounding: 0
    readonly property var deco: (ShellState.hypr || {}).decoration || ({})
    readonly property bool shown: deco.blur_enabled !== false && !((ShellState.layout || {}).wallProcedural || "")
    readonly property real strength: Math.max(1, Number(deco.blur_size ?? 6)) * Math.pow(1.6, Math.max(1, Number(deco.blur_passes ?? 3)) - 1)
    readonly property int grain: [32, 48, 72, 110, 170, 260].find(w => w >= 900 / strength) || 260       // few sizes: a slider does not read the picture again at each step
    readonly property bool soft: GraphicsInfo.api === GraphicsInfo.Software
    component Copy: Image {
        x: -root.at.x; y: -root.at.y; width: root.screenSize.width; height: root.screenSize.height
        source: { const p = String(WallpaperService.current || ""); return !root.shown || !p ? "" : p.startsWith("file://") ? p : "file://" + p.split("/").map(encodeURIComponent).join("/") }
        sourceSize: Qt.size(root.grain, 0)
        fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; retainWhileLoading: true
        Accessible.ignored: true
    }
    Loader { anchors.fill: parent; active: root.shown && !root.soft; sourceComponent: ClippingRectangle { color: "transparent"; radius: root.rounding; Copy {} } }
    Loader { anchors.fill: parent; active: root.shown && root.soft; sourceComponent: Item { clip: true; Copy {} } }
}
