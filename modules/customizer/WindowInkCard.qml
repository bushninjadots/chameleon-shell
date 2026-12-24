pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WindowInkCard — THEME › INK: the ink that draws a window's outline as it opens and closes (modules/WindowInk.qml).
CustomizerCard {
    title: "Window ink"
    badge: (ShellState.theme || {}).windowInk !== false ? "ON" : "OFF"
    searchWords: "app icon open close move float workspace"
    description: "Ink draws a window's outline as it opens and gathers it in as it closes."
    InkOffNote {}
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Ink when a window opens or closes"
        enabled: !InkLevel.plain
        checked: (ShellState.theme || {}).windowInk !== false
        // modules/WindowInk.qml: the Inkform orb assembles a window's outline as it opens and gathers it in as it closes
        onToggled: on => ShellState.set("theme", "windowInk", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Use the app icon's own colours"
        enabled: !InkLevel.plain && (ShellState.theme || {}).windowInk !== false
        checked: (ShellState.theme || {}).windowInkOriginal === true
        // off: the app icon the ink forms is drawn in Matugen colours; on: in the icon's original colours
        onToggled: on => ShellState.set("theme", "windowInkOriginal", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Also when a window moves or floats"
        enabled: !InkLevel.plain && (ShellState.theme || {}).windowInk !== false
        checked: (ShellState.theme || {}).windowInkMove !== false
        onToggled: on => ShellState.set("theme", "windowInkMove", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Also when the workspace changes"
        enabled: !InkLevel.plain && (ShellState.theme || {}).windowInk !== false
        checked: (ShellState.theme || {}).windowInkWorkspace !== false
        onToggled: on => ShellState.set("theme", "windowInkWorkspace", on)
    }
}
