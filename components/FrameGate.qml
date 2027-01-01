import QtQuick

// FrameGate — lets a window draw once per step of its own clock. Qt draws a picture again when a layer inside it has changed
// (layer.enabled, ShaderEffectSource): at 30 steps a second that is 60 pictures, every second one the same. So the window is
// held (QsWindow.updatesEnabled) as soon as a picture is on its way, until the next step() opens it.
// Only for a window in which nothing else moves: whatever changes between two steps is seen with the next one.
Item {
    id: gate
    required property var target           // the PanelWindow
    property bool active: false            // while its clock runs; otherwise the window is left alone
    readonly property bool able: gate.target !== null && gate.target.updatesEnabled !== undefined
    property bool held: false
    visible: false

    function step() { if (gate.held) gate._open() }
    function _open() { gate.held = false; late.stop(); if (gate.able) gate.target.updatesEnabled = true }
    function _hold() { if (!gate.active || !gate.able || gate.held) return; gate.held = true; gate.target.updatesEnabled = false; late.restart() }
    onActiveChanged: if (!gate.active && gate.held) gate._open()
    Component.onDestruction: if (gate.held) gate._open()

    Connections {
        target: gate.active ? gate.Window.window : null
        // the picture is taken over right after this; the layer asks for the second one only then
        function onAfterAnimating() { if (!gate.held) Qt.callLater(gate._hold) }
    }
    Timer { id: late; interval: 1200; onTriggered: gate._open() }      // a clock that stalls (the slowest steps once a second) must not leave the window frozen
}
