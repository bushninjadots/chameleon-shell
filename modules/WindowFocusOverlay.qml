pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// WindowFocusOverlay — a click-through layer (empty input mask) that frames the focused window.
//   hairline: quiet 1px frame (minimal, Figma slice 01)
//   clamps:   vermilion L-clamps outside the corners + [SYS.CHECK // ACTIVE_WINDOW] tab + class tag + XP/Y readout
//   none:     nothing
// Geometry comes from `hyprctl activewindow -j`, refreshed on Hyprland window events (debounced).
PanelWindow {
    id: win
    readonly property var wf: ShellState.geometry.windowFocus || {}
    readonly property string mode: wf.mode || "hairline"
    readonly property real pad: wf.padding !== undefined ? wf.padding : 12
    readonly property var mon: Hyprland.monitorFor(screen)

    property var aw: null      // { x, y, w, h, cls, fullscreen } relative to this screen
    readonly property bool show: mode !== "none" && aw !== null && !aw.fullscreen

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-focus"
    WlrLayershell.layer: WlrLayer.Top

    Process {
        id: query
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let j = null
                try { j = JSON.parse(text) } catch (e) {}
                if (!j || !j.at || !win.mon || j.monitor !== win.mon.id) { win.aw = null; return }
                const sx = win.mon.x, sy = win.mon.y, sc = win.mon.scale || 1
                win.aw = { x: (j.at[0] - sx) / 1, y: (j.at[1] - sy) / 1, w: j.size[0], h: j.size[1],
                           cls: (j.class || "window").toUpperCase(), fullscreen: (j.fullscreen || 0) > 0 }
            }
        }
    }
    Timer { id: debounce; interval: 40; onTriggered: if (!query.running) query.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (["activewindowv2", "movewindowv2", "windowtitlev2", "closewindow", "openwindow", "fullscreen",
                 "workspacev2", "focusedmonv2", "changefloatingmode", "resizewindow", "configreloaded"].indexOf(e.name) !== -1)
                debounce.restart()
        }
    }
    // floating windows can be dragged without an event per frame; poll gently while something is focused
    Timer { interval: 500; repeat: true; running: win.show; onTriggered: debounce.restart() }
    Component.onCompleted: query.running = true

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.8
    }

    Item {
        id: frame
        visible: win.show
        x: win.aw ? win.aw.x - win.pad : 0
        y: win.aw ? win.aw.y - win.pad : 0
        width: win.aw ? win.aw.w + win.pad * 2 : 0
        height: win.aw ? win.aw.h + win.pad * 2 : 0
        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        // hairline
        Rectangle {
            visible: win.mode === "hairline"
            anchors.fill: parent
            color: "transparent"; border.width: 1; border.color: Theme.hairline
        }

        // clamps
        Repeater {
            model: win.mode === "clamps" ? 4 : 0
            Item {
                id: cl
                required property int index
                readonly property bool atR: index === 1 || index === 2
                readonly property bool atB: index >= 2
                width: 30; height: 30
                x: atR ? frame.width - width : 0
                y: atB ? frame.height - height : 0
                Rectangle { width: 30; height: 3; color: Theme.signal; y: cl.atB ? 27 : 0 }
                Rectangle { width: 3; height: 30; color: Theme.signal; x: cl.atR ? 27 : 0 }
            }
        }
        Rectangle {
            visible: win.mode === "clamps"
            x: 12; y: -24; height: 22; width: tab.implicitWidth + 24
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.9)
            Mono { id: tab; anchors.centerIn: parent; text: "[SYS.CHECK // ACTIVE_WINDOW]"; color: Theme.signal }
        }
        Rectangle {
            visible: win.mode === "clamps"
            anchors.right: parent.right; anchors.rightMargin: 40; y: -20; height: 16; width: tag.implicitWidth + 16
            color: Theme.textSecondary
            Mono { id: tag; anchors.centerIn: parent; text: win.aw ? win.aw.cls : ""; color: Theme.base; font.pixelSize: Theme.sizeXs }
        }
        Mono {
            visible: win.mode === "clamps"
            x: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 6
            text: win.aw ? "XP " + Math.round(win.aw.x) + " / Y " + Math.round(win.aw.y) : ""
            color: Theme.muted; font.pixelSize: Theme.sizeXs
        }
    }
}
