pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "../theme/Oklch.js" as OK
import "../theme/Contrast.js" as Contrast

// Export the same targets the shell glides toward. No frame-by-frame writes.
QtObject {
    id: root
    required property string toolDir
    required property bool available
    readonly property bool active: available && !ShellState.safeMode && Theme.settled && Theme.fromMatugen && Theme.okPalette && !Theme.matugenError
    readonly property string snapshot: active ? JSON.stringify(colors()) : ""
    function hex(c) {
        return "#" + [c.r, c.g, c.b].map(n => Math.round(n * 255).toString(16).padStart(2, "0")).join("")
    }
    function colors() {
        const base = Theme._base, surface = Theme._surface, elevated = Theme._elevated
        const backgrounds = [base, surface, elevated].map(c => Qt.color(hex(c)))
        // Check the actual eight-bit export, including decorative hues used for file names.
        const ink = c => hex(Contrast.floorColor(Qt.color(hex(c)), backgrounds, 4.5))
        return {
            base: hex(base), surface: hex(surface), elevated: hex(elevated),
            text: ink(Theme._text), muted: ink(Theme._muted), signal: ink(Theme._signal),
            on: hex(base), nominal: ink(Theme._nominal), warning: ink(Theme._warning),
            secondary: ink(Theme._prismSecondary), tertiary: ink(Theme._prismTertiary),
            line: hex(OK.mix(base, Theme._text, 0.28)),
            primaryFill: hex(OK.mix(surface, Theme._signal, 0.56)),
            secondaryFill: hex(OK.mix(surface, Theme._prismSecondary, 0.46))
        }
    }

    // Matugen can regenerate identical tokens but replace every app file.
    function schedule() { if (active) settle.restart() }
    onSnapshotChanged: schedule()
    property Connections updates: Connections {
        target: Theme
        function onMatugenDataChanged() { root.schedule() }
    }
    property Timer settle: Timer {
        interval: 350
        onTriggered: {
            if (!root.snapshot) return
            if (worker.running) { restart(); return }
            worker.command = ["python3", root.toolDir + "/desktop-palette.py", root.snapshot]
            worker.running = true
        }
    }
    property Process worker: Process {
        stdout: SplitParser {
            onRead: app => {
                if (app === "hyprland") Hypr.reloadDesktopPalette()
                if (app === "kitty" && Quickshell.env("USER"))
                    Quickshell.execDetached(["pkill", "-USR1", "-u", Quickshell.env("USER"), "-x", "kitty"])
            }
        }
        onExited: code => { if (code !== 0) console.warn("Desktop palette export failed", code) }
    }
}
