import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// NightLightCard — THEME › COLOURS & TEXT: the warm screen in the evening (NightLightService). The Control Center has the same switch.
CustomizerCard {
    title: qsTr("Night light")
    searchWords: "blue light warm evening eyes hyprsunset"
    badge: NightLightService.enabled ? NightLightService.temperature + " K" : qsTr("OFF")
    description: qsTr("Makes the whole screen warmer. It stays as you set it until you log out.")
    TacticalToggle {
        settingsRow: true
        // units-check: allow kept for the session by NightLightService, not in the settings files
        label: qsTr("Night light")
        checked: NightLightService.enabled
        onToggled: on => NightLightService.setEnabled(on)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        // units-check: allow kept for the session by NightLightService, not in the settings files
        label: qsTr("Warmth (lower is warmer)")
        from: 2500; to: 6000; step: 100; unit: " K"; displayScale: 1
        value: NightLightService.temperature
        onMoved: v => NightLightService.setTemperature(v)
    }
    CustomizerNote { visible: NightLightService.error.length > 0; color: Theme.warning; text: "[!] " + NightLightService.error }
}
