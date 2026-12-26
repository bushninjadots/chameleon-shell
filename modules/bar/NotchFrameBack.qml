import QtQuick
import qs.services
import qs.components

// NotchFrameBack — a grown notch of a bar that is one with the screen frame. The frame's plate lies under the windows
// (ScreenBezelLayer), so the part of a notch that reaches over a window needs its own ground here, in the frame's finish.
// At rest there is nothing: the frame keeps the resting notch clear of windows.
Item {
    id: back
    required property var bar
    required property Item hostBox
    readonly property bool on: Boolean(bar && bar.frameMode === "fused" && bar.single && bar.baseNotches && bar.baseNotches.length > 0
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
            stepQuiet: true
        }
    }
}
