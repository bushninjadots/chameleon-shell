pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services
import "PetFloor.js" as PF
import "PetColor.js" as PC

// PetSenses — what the desk pet notices (spec: docs/superpowers/specs/2026-12-01-desk-pet-v2-design.md): HUD cards on
// the floor (keep-outs), windows over the floor (peeks; holds Hypr.windowUsers only while he is awake), the wallpaper
// colour under his feet (sampled once per settle from a 96×54 copy, never per frame) and new toasts/captures (snacks).
Item {
    id: root
    required property var pet

    readonly property var scr: root.pet.screen
    readonly property real floorTop: scr ? scr.height - ShellState.bottomBarReservedHeight - root.pet.floorH : 0
    readonly property bool awake: root.pet.visible && root.pet.brain.state !== "sleep"
    property bool holdingWindows: false
    property int toastCount: NotificationService.activeToasts.length
    property real sampleX: -1
    readonly property string wallpaper: WallpaperService.current || ""
    // file URL with every path segment encoded (#, %, ?, spaces)
    readonly property string wallpaperUrl: root.wallpaper ? "file://" + root.wallpaper.split("/").map(s => encodeURIComponent(s)).join("/") : ""
    readonly property color themeSkin: Theme.prismPrimary
    onThemeSkinChanged: if (root.sampleX >= 0) canvas.requestPaint(); else root.apply(null)      // theme changed: re-mix the skin
    Connections {
        target: Theme
        function onPrismTertiaryChanged() { if (root.sampleX >= 0) canvas.requestPaint(); else root.apply(null) }
        function onPrismSecondaryChanged() { if (root.sampleX >= 0) canvas.requestPaint(); else root.apply(null) }
    }

    width: 96; height: 54
    visible: true
    opacity: 0                              // paints its sample canvas, never shows it

    // nothing sits on the floor any more
    function keepOuts() { return [] }
    // the window over floor x on the focused workspace, in global px (null: bare floor)
    function coveredAt(x) {
        if (!root.scr || !root.holdingWindows) return null
        const ws = Hyprland.monitorFor(root.scr)?.activeWorkspace?.id ?? -1
        const gx = root.scr.x + root.pet.margins.left + x
        return PF.covered(gx, Hypr.clients, { top: root.scr.y + root.floorTop, h: root.pet.floorH }, ws)
    }
    function settledAt(x) {
        root.sampleX = x; canvas.requestPaint()
        Ui.petNearCorner = PF.nearCorner(x, root.pet.width)     // corner neighbours lift only while he is near
    }
    function tertiary() { return { r: Theme.prismPrimary.r, g: Theme.prismPrimary.g, b: Theme.prismPrimary.b } }
    function apply(rgb) {
        const c = rgb ? PC.readable(rgb, root.tertiary()) : root.tertiary()
        const old = root.pet.skinColor
        const delta = Math.abs(old.r - c.r) + Math.abs(old.g - c.g) + Math.abs(old.b - c.b)
        if (delta < 0.04) return                 // the same patch of wall: no glide (each one re-fills every body shape)
        // a big change (new wallpaper / theme): he sheds the old skin in patches (PetQuirks)
        if (root.pet.quirks && delta > 0.35) root.pet.quirks.shed(old)
        glide.from = old
        glide.to = Qt.rgba(c.r, c.g, c.b, 1)
        glide.step = 0
        if (Theme.animMs(900) <= 0) { glide.stop(); root.pet.skinColor = glide.to } else glide.restart()
    }
    // the skin glides to a new sample at ~15 steps a second, not every frame: each step re-fills every ShapePath of
    // every pet body, which at 60 fps cost 15-20% CPU for each settle (chameleon-sc38). Ease out cubic over 900 ms.
    Timer {
        id: glide
        property color from
        property color to
        property int step: 0
        readonly property int steps: Math.max(1, Math.round(Theme.animMs(900) / 66))
        interval: 66; repeat: true
        onTriggered: {
            step++
            const k = Math.min(1, step / steps), t = 1 - Math.pow(1 - k, 3)
            root.pet.skinColor = Qt.rgba(from.r + (to.r - from.r) * t, from.g + (to.g - from.g) * t, from.b + (to.b - from.b) * t, 1)
            if (k >= 1) stop()
        }
    }

    onAwakeChanged: {
        if (root.awake === root.holdingWindows) return
        root.holdingWindows = root.awake
        Hypr.windowUsers += root.awake ? 1 : -1
    }
    Component.onDestruction: if (root.holdingWindows) Hypr.windowUsers -= 1

    // the wallpaper decoded straight to sample size (Canvas.loadImage would decode it at full resolution, ~30 MB for 4K)
    Image {
        id: wallImg
        visible: false
        asynchronous: true
        cache: false
        source: root.wallpaperUrl
        sourceSize: Qt.size(192, 108)
        onSourceChanged: if (root.sampleX >= 0) root.apply(null)
        onStatusChanged: if (wallImg.status === Image.Ready) canvas.requestPaint()
    }

    Canvas {
        id: canvas
        width: 96; height: 54
        renderStrategy: Canvas.Immediate
        onPaint: {
            if (root.sampleX < 0) return
            if (!root.wallpaperUrl || wallImg.status !== Image.Ready) { root.apply(null); return }
            const ctx = canvas.getContext("2d")
            ctx.drawImage(wallImg, 0, 0, 96, 54)
            const w = Math.max(1, root.pet.width)
            const px = Math.max(1, Math.min(94, Math.floor((root.pet.margins.left + root.sampleX) / (root.scr ? root.scr.width : w) * 96)))
            const row = Math.max(1, Math.min(52, Math.floor((root.floorTop + root.pet.floorH - 20) / (root.scr ? root.scr.height : 1080) * 54)))
            // Sample a 3x3 patch around his feet instead of a single pixel (avoids stray dark/noisy pixels)
            const d = ctx.getImageData(px - 1, row - 1, 3, 3).data
            let r = 0, g = 0, b = 0
            for (let i = 0; i < d.length; i += 4) { r += d[i]; g += d[i + 1]; b += d[i + 2] }
            const n = d.length / 4
            root.apply({ r: r / (n * 255), g: g / (n * 255), b: b / (n * 255) })
        }
    }

    // snacks: a new toast (aim top-right) or a finished capture (aim bottom-right), while awake
    onToastCountChanged: {
        if (root.toastCount > (root.lastToasts || 0) && root.awake) root.pet.snack(-Math.PI / 3)
        root.lastToasts = root.toastCount
    }
    property int lastToasts: 0
    Component.onCompleted: root.lastToasts = root.toastCount
    Connections {
        target: CaptureService
        function onSaved(kind, path) { if (root.awake) root.pet.snack(0) }
    }
}
