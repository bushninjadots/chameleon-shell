import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components

// NotchFrameBack — a grown notch of a bar that is one with the screen frame. The frame's plate lies under the windows
// (ScreenBezelLayer), so the part of a notch that reaches over a window needs its own ground here, in the frame's finish.
// At rest there is nothing: the frame keeps the resting notch clear of windows.
// While music moves the frame (FrameMusicLayer) its line is the one outline, and its plate the ground: this stays away, but
// for a notch that reaches over a window, which hides the frame.
Item {
    id: back
    required property var bar
    required property Item hostBox
    readonly property var desk: bar && bar.screen ? Hyprland.monitorFor(bar.screen)?.activeWorkspace ?? null : null
    readonly property bool overWindows: ((desk?.toplevels?.values) || []).length > 0 && (ShellState.geometry.frameMusic || {}).layer !== "top"
    readonly property bool swollen: Boolean(bar) && Ui.frameSwell[bar.outputName] === true && !overWindows
    readonly property bool on: !swollen && Boolean(bar && bar.frameMode === "fused" && bar.single && bar.baseNotches && bar.baseNotches.length > 0
        && bar.notchDepth > bar.baseNotches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) + 0.5)
    parent: hostBox
    z: -2
    y: bar && !bar.isBottom ? bar.barH : 0
    width: hostBox.width
    height: on ? bar.notchDepth : 0
    clip: true
    Loader {
        active: back.on
        sourceComponent: AdaptiveContainer {
            y: -back.y; width: back.hostBox.width; height: back.hostBox.height
            edge: back.bar.edge; notches: back.bar.notchList; corners: back.bar.flatEdgeCorners
            useBezelFinish: true; panelOpacity: Math.max(0.94, ShellState.bezelFinish.opacity)
            stepQuiet: true; onBar: true
        }
    }
}
