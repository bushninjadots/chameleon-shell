pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import qs.services
import qs.components
import qs.modules.inkfx
import "inkfx/InkFx.js" as FX

// DropInk — Inkform around the kitty dropdown terminal (Super+`), played by integrations/dropdown/dropdown.sh
// through IPC (dropInk open|close "x,y,w,h"). Kitty draws its own window, so the ink lives on a click-through
// overlay above it. It is the search's own Inkform (modules/inkfx: InkOrb + InkFx.js, shared with WindowInk).
//   open  (~1s):  the orb blooms under the bar and pulls the screen's ink dust into itself; ink grains then fly
//                 out of it on curled paths and assemble the sheet's rim, stroke by stroke from the top centre
//                 down both sides; the grains settle into the solid 1px border and the orb folds away
//   close (~0.5s): the rim's grains fly back into the orb, which closes
// The rim: a 1px border like Hyprland's window border (matugen primary, ~93%), shown while the dropdown is mapped.
// Hyprland's openlayer / closelayer events say when (that also covers kitty hiding itself on focus loss); the
// sheet's place comes from the file dropdown.sh writes after each open and resize.
// Drawn on the GPU (inkfx/InkGrains). Nothing exists between effects (Loader), and nothing plays under reduced motion.
Scope {
    id: fx
    property string mode: "open"
    property rect sheet: Qt.rect(288, 44, 1344, 470)
    property bool playing: false
    readonly property int openMs: 1000
    readonly property int closeMs: 520

    readonly property bool motionAllowed: !InkLevel.plain && !ContextProfile.lowMotion && !ContextProfile.suspendOverlays
    onMotionAllowedChanged: if (!motionAllowed) playing = false
    function play(m, geo) {
        if (!motionAllowed) return
        const p = String(geo || "").split(",").map(Number)
        if (p.length === 4 && p.every(v => isFinite(v)) && p[2] > 40 && p[3] > 20) sheet = Qt.rect(p[0], p[1], p[2], p[3])
        mode = m === "close" ? "close" : "open"
        playing = true
        replay()
    }

    property bool dropShown: false
    property rect rimRect: sheet

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "openlayer" && event.name !== "closelayer") return
            if (String(event.data).trim() !== "kitty-quick-access") return
            fx.dropShown = event.name === "openlayer"
            if (fx.dropShown) geoFile.reload()
        }
    }
    FileView {
        id: geoFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/chameleon-dropdown-geo"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const p = String(text()).trim().split(",").map(Number)
            if (p.length === 4 && p.every(v => isFinite(v)) && p[2] > 40 && p[3] > 20) fx.rimRect = Qt.rect(p[0], p[1], p[2], p[3])
        }
    }

    // where the sheet hangs: just under the bar's strip and over a notch. dropdown.sh reads it
    readonly property string under: {
        if (!ShellState.barGeometryReady) return ""
        const b = ShellState.bar("top"), deep = b.shape === "notch" && b.attach !== "center-flush" && b.notches ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
        return String(Math.max(0, Math.round(ShellState.topBarReservedHeight - deep)))
    }
    onUnderChanged: if (under) topFile.setText(under + "\n")
    FileView { id: topFile; path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/chameleon-dropdown-top"; atomicWrites: true; printErrors: false }

    signal replay()
    // one overlay for the effect and the rim, kept mapped for as long as the dropdown is shown: a layer that
    // unmaps makes Hyprland refocus, and kitty (hide_on_focus_loss) would hide again right after opening
    Loader {
        active: fx.playing || fx.dropShown
        sourceComponent: PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
            }
            anchors { top: true; left: true; right: true }
            implicitHeight: Math.min(screen ? screen.height : 1080, Math.max(fx.sheet.y + fx.sheet.height, fx.rimRect.y + fx.rimRect.height) + 64)
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region {}                                  // click-through: the terminal keeps every click
            WlrLayershell.namespace: "chameleon-dropink"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            readonly property bool open: fx.mode === "open"
            readonly property real dur: Theme.animMs(open ? fx.openMs : fx.closeMs)
            property real now: 0                             // Date.now(), moved every frame while playing
            readonly property real ms: effect ? Math.max(0, now - effect.born) : 0   // time into the effect
            property real time: 0                            // the orb's living time, as in the search
            property var effect: null                        // InkFx.make(...), drawn by InkGrains

            function start() {
                now = Date.now()
                effect = FX.make(fx.sheet, open, dur, { dustArea: Qt.rect(0, 0, width, height), maxGrains: 1200, dust: 360, born: now })
            }
            Component.onCompleted: if (fx.playing) start()
            Connections { target: fx; function onReplay() { win.start() } }

            FrameAnimation {                                 // every frame: the GPU draws, the CPU only moves the clock
                running: fx.playing && win.effect !== null
                onTriggered: {
                    win.now = Date.now(); win.time += Math.min(0.05, frameTime)
                    if (win.ms >= win.dur) fx.playing = false
                }
            }

            WallpaperTex { id: wallTex }
            InkOrb {
                cx: win.effect ? win.effect.cx : 0
                cy: win.effect ? win.effect.cy : 0
                orbScale: fx.playing && win.effect ? FX.orbScale(win.effect, win.ms) : 0
                time: win.time
                wallTex: wallTex
            }

            Rectangle {
                id: edge
                x: fx.rimRect.x - 1; y: fx.rimRect.y - 1
                width: fx.rimRect.width + 2; height: fx.rimRect.height + 2
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.93)
                visible: fx.dropShown
                opacity: !fx.motionAllowed ? 1 : 0
                onVisibleChanged: if (visible && fx.motionAllowed) { opacity = 0; rimFade.restart() }
                SequentialAnimation on opacity {
                    id: rimFade
                    running: fx.motionAllowed && fx.dropShown
                    PauseAnimation { duration: Theme.animMs(fx.openMs * 0.72) }   // the grains land on the rim first
                    NumberAnimation { to: 1; duration: Theme.animMs(fx.openMs * 0.2); easing.type: Easing.OutCubic }
                }
            }

            Loader {
                anchors.fill: parent
                active: fx.playing && win.effect !== null
                sourceComponent: InkGrains {
                    anchors.fill: parent
                    fx: win.effect
                    now: win.now; livingTime: win.time
                }
            }
        }
    }
}
