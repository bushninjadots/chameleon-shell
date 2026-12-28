pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.visuals
import "../visuals/Visuals.js" as V

// VisualsCard — PANELS › MUSIC: the visualiser screen (modules/visuals). Everything here is on the screen itself too, apart
// from how often the look changes.
CustomizerCard {
    id: card
    required property var ctx
    function put(label, key, v) { card.ctx.risky(label, () => VisualsState.put(key, v)) }
    title: qsTr("Visualiser screen")
    searchWords: "milkdrop winamp projectm full screen visuals music"
    description: qsTr("Visuals that move with your music, over the whole screen. Open it with the button on Inkwell, from the launcher, or here. The arrow keys change the look, Esc closes it. The visuals move fast and flicker; Calm makes them gentle.")

    CustomizerChoice { text: qsTr("OPEN IT NOW"); onPicked: VisualsState.toggle(Hyprland.focusedMonitor?.name || "") }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Look")
        settingFile: "layout"; settingPath: "visuals.look"
        options: V.looks(InkLevel.off).map(l => ({ v: l.id, t: l.name.toUpperCase() }))
        current: VisualsState.look
        onChose: v => card.put("Visualiser look", "look", v)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Change the look by itself")
        checked: VisualsState.auto
        settingFile: "layout"; settingPath: "visuals.auto"
        onToggled: on => card.put("Visualiser changes", "auto", on)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: "visuals.every"
        enabled: VisualsState.auto
        opacity: enabled ? 1 : 0.5
        label: qsTr("A new look every")
        from: 10; to: 300; step: 5; unit: " s"; displayScale: 1
        value: VisualsState.every
        onMoved: v => card.put("Visualiser changes", "every", Math.round(v))
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Visualiser colours")
        settingFile: "layout"; settingPath: "visuals.colours"
        options: [ { v: "wallpaper", t: qsTr("THE WALLPAPER'S") }, { v: "all", t: qsTr("ALL COLOURS") } ]
        current: VisualsState.all ? "all" : "wallpaper"
        onChose: v => card.put("Visualiser colours", "colours", v)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Calm visuals")
        checked: VisualsState.calm
        settingFile: "layout"; settingPath: "visuals.calm"
        onToggled: on => card.put("Calm visuals", "calm", on)
    }
}
