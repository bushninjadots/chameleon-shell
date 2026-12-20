pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// DeskPetCard — DESKTOP › DOCK & PET: the Cham desk pet switch.
CustomizerCard {
    title: "Desk pet"
    badge: ((ShellState.hud.pet || {}).enabled === true) ? "ON" : "OFF"
    description: "Cham reacts to your vitals, music and window focus in the bottom-right corner."
    TacticalToggle {
        settingsRow: true
        label: qsTr("Desk pet")
        checked: (ShellState.hud.pet || {}).enabled === true
        onToggled: on => ShellState.set("hud", "pet.enabled", on)
    }
}
