pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// ProceduralWallpaper — the generated wallpaper on one screen (pen.dev sandbox procedural styles). shell.qml creates
// one per screen only while layout.wallProcedural is set. Background layer, created after awww's surface, so it
// draws over the image wallpaper and under every Bottom/Top layer (bezel, desk HUD, wallswap, bars) and all windows.
// Pointer-transparent, except for the Faultline, Silk and Koi styles: then the bare desktop takes pointer motion so the
// dot field can bend toward the pointer (Koi: a koi comes to look), and workspace switches / new notifications send a
// ripple along the fault (Koi: startle the koi / drop food). Koi alone takes clicks: left = cat paw, right = food. Pauses (keeps its last frame) while a fullscreen window covers the screen.
PanelWindow {
    id: win
    required property var modelData
    readonly property bool covered: (Hyprland.monitorFor(win.screen)?.activeWorkspace?.hasFullscreen ?? false) === true

    screen: win.modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.base
    // the lens needs hover events, so only the Faultline and Silk styles take input (and only over bare desktop: windows and
    // upper layers sit above this Background surface); every other style stays fully pointer-transparent
    readonly property bool lensing: wall.config !== null && (wall.config.style === "faultline" || wall.config.style === "silk" || wall.config.style === "koi") && !Theme.reducedMotion && !ContextProfile.lowMotion && !win.covered
    Region { id: noInput }
    Region { id: allInput; item: wall }
    mask: win.lensing ? allInput : noInput
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "chameleon-procwall"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Faultline skin: windows press into the dot field (WallImprint -> wall-faultline.frag "imprint" texture)
    readonly property bool imprinting: ShellState.layout.skin === "faultline" && (ShellState.layout.wallProcedural || "") === "faultline"
    Loader {
        id: imprint
        active: win.imprinting
        width: win.width; height: win.height
        visible: false
        sourceComponent: WallImprint { screen: win.screen; width: imprint.width; height: imprint.height }
    }

    ProceduralWallpaperContent {
        id: wall
        anchors.fill: parent
        pointer: Qt.point(hover.point.position.x / Math.max(1, wall.width), hover.point.position.y / Math.max(1, wall.height))
        pointerInside: hover.hovered

        // A screen reader can trigger either action without a pointer position.
        Repeater {
            model: win.lensing && wall.koi ? 2 : 0
            delegate: Item {
                required property int index
                width: wall.width / 2
                height: wall.height
                x: index * width
                Accessible.role: Accessible.Button
                Accessible.name: index === 0 ? qsTr("Make a paw splash") : qsTr("Feed the koi")
                Accessible.onPressAction: {
                    if (index === 0) wall.paw(wall.width / 2, wall.height / 2)
                    else wall.feed(wall.width / 2, wall.height / 2)
                }
            }
        }

        HoverHandler { id: hover; enabled: win.lensing; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad }
        TapHandler {
            enabled: win.lensing && wall.koi
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onTapped: (point, button) => button === Qt.RightButton ? wall.feed(point.position.x, point.position.y) : wall.paw(point.position.x, point.position.y)
        }

        imprintItem: imprint.item
        choice: ShellState.layout.wallProcedural || ""
        params: ShellState.layout.wallProceduralParams ?? null
        active: !win.covered
        idle: (Hyprland.monitorFor(win.screen)?.activeWorkspace?.toplevels?.values?.length ?? 0) > 0
        tag: win.screen ? win.screen.name : "pond"
    }

    // ripple triggers (Faultline, Silk and Koi; pulse() is a no-op unless the lens is live): this screen's workspace switch,
    // its direction picking the side the pulse starts from, and a new notification (newest timestamp grows; not in DND)
    readonly property int wsId: Hyprland.monitorFor(win.screen)?.activeWorkspace?.id ?? 0
    property int lastWs: 0
    onWsIdChanged: {
        if (win.lastWs > 0 && win.wsId > 0 && win.wsId !== win.lastWs) {
            wall.pulse(win.wsId > win.lastWs ? 1 : -1)
            wall.glide(win.wsId > win.lastWs ? 1 : -1)
        }
        win.lastWs = win.wsId
    }
    property double lastNote: Date.now()
    Connections {
        target: NotificationService
        function onNotificationsChanged() {
            const n = (NotificationService.notifications || [])[0]
            if (!n || !(n.timestamp > win.lastNote)) return
            win.lastNote = n.timestamp
            if (!NotificationService.dnd) wall.notify()
        }
    }
    Component.onCompleted: win.lastWs = win.wsId
}
