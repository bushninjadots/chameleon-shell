pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// AppDockCard — DESKTOP › DOCK, PET & ASH: app dock, auto-hide and hover magnification.
CustomizerCard {
    id: card
    readonly property bool on: (ShellState.layout.appDock || {}).enabled === true
    title: "App dock"
    badge: card.on ? "ON" : "OFF"
    description: "A dock at the bottom of the screen with your pinned and open apps."
    TacticalToggle {
        settingsRow: true
        label: qsTr("App dock")
        checked: card.on
        onToggled: on => ShellState.set("layout", "appDock.enabled", on)
    }
    TacticalToggle {
        settingsRow: true
        enabled: card.on
        label: qsTr("Hide until the pointer comes near")
        checked: (ShellState.layout.appDock || {}).autoHide !== false
        onToggled: on => ShellState.set("layout", "appDock.autoHide", on)
    }
    TacticalToggle {
        settingsRow: true
        enabled: card.on
        label: qsTr("Grow icons under the pointer")
        checked: (ShellState.layout.appDock || {}).magnification !== false
        onToggled: on => ShellState.set("layout", "appDock.magnification", on)
    }
}
