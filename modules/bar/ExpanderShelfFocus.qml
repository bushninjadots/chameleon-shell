import QtQuick

// Coordinates the layer-bar grab and the native grab for a keyboard-opened shelf.
Item {
    id: focus
    required property var bar
    required property Item opener
    property bool keyboard: false
    readonly property bool waiting: handoff.running
    signal dismissed()

    function begin() {
        if (!bar?.keyMode) return
        keyboard = true
        bar.keyboardShelfOwner = focus
        handoff.restart()
    }

    function end() {
        if (!keyboard) return
        keyboard = false
        handoff.stop()
        if (bar?.keyboardShelfOwner === focus) bar.keyboardShelfOwner = null
        if (bar?.keyMode) opener.forceActiveFocus(Qt.ShortcutFocusReason)
    }

    Timer { id: handoff; interval: 80 }
    Connections {
        target: focus.bar?.keyMode !== undefined ? focus.bar : null
        function onKeyModeChanged() { if (focus.keyboard && !focus.bar.keyMode) focus.dismissed() }
    }
    Component.onDestruction: if (bar?.keyboardShelfOwner === focus) bar.keyboardShelfOwner = null
}
