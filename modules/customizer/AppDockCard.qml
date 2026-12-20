pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// AppDockCard — DESKTOP › DOCK & PET: app dock, auto-hide and hover magnification.
CustomizerCard {
    title: "App dock"
    badge: ((ShellState.layout.appDock || {}).enabled === true) ? "ON" : "OFF"
    description: "Floating bottom launcher dock combining pinned apps and running windows."
    TacticalToggle {
        settingsRow: true
        label: qsTr("Enable app dock")
        checked: (ShellState.layout.appDock || {}).enabled === true
        onToggled: on => ShellState.set("layout", "appDock.enabled", on)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Auto-hide dock")
        checked: (ShellState.layout.appDock || {}).autoHide !== false
        onToggled: on => ShellState.set("layout", "appDock.autoHide", on)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Hover magnification")
        checked: (ShellState.layout.appDock || {}).magnification !== false
        onToggled: on => ShellState.set("layout", "appDock.magnification", on)
    }
}
