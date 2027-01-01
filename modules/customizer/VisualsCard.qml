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
    function put(key, v) { VisualsState.put(key, v) }
    Component.onCompleted: Milkdrop.users++
    Component.onDestruction: Milkdrop.users--
    title: qsTr("Visualiser screen")
    searchWords: "milkdrop winamp projectm full screen visuals music"
    description: qsTr("Visuals that move with your music, over the whole screen. Open it with the button on Inkwell, from the launcher, or here. The arrow keys change the look, Esc closes it. The visuals move fast and flicker; Calm makes them gentle.")

    CustomizerChoice { text: qsTr("Open it now"); onPicked: VisualsState.toggle(Hyprland.focusedMonitor?.name || "") }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Look")
        settingFile: "layout"; settingPath: "visuals.look"
        options: V.looks(InkLevel.off).map(l => ({ v: l.id, t: l.name.toUpperCase() })).concat(Milkdrop.there ? [{ v: "milkdrop", t: qsTr("MilkDrop presets") }] : [])
        current: VisualsState.cfg.look === "milkdrop" && Milkdrop.there ? "milkdrop" : VisualsState.look
        onChose: v => card.put("look", v)
    }
    CustomizerNote { text: Milkdrop.there ? qsTr("%1 real MilkDrop presets are here. Search them, and mark your favourites, on the screen itself.").arg(Milkdrop.pack.toLocaleString(Qt.locale(), "f", 0)) : qsTr("There are also thousands of real MilkDrop presets, made by fans over twenty years. They are an extra: about 15 MB to download, 130 MB on disk. A terminal opens and may ask for your password.") }
    CustomizerChoice { visible: Milkdrop.settled && !Milkdrop.there; text: qsTr("Get the MilkDrop presets"); onPicked: Milkdrop.fetch() }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Change the look by itself")
        checked: VisualsState.auto
        settingFile: "layout"; settingPath: "visuals.auto"
        onToggled: on => card.put("auto", on)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        settingFile: "layout"; settingPath: "visuals.every"
        enabled: VisualsState.auto
        opacity: enabled ? 1 : 0.5
        label: qsTr("A new look every")
        from: 10; to: 300; step: 5; unit: " s"; displayScale: 1
        value: VisualsState.every
        onMoved: v => card.put("every", Math.round(v))
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Visualiser colours")
        settingFile: "layout"; settingPath: "visuals.colours"
        options: [ { v: "wallpaper", t: qsTr("The wallpaper's") }, { v: "all", t: qsTr("All colours") } ]
        current: VisualsState.all ? "all" : "wallpaper"
        onChose: v => card.put("colours", v)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Calm visuals")
        checked: VisualsState.calm
        settingFile: "layout"; settingPath: "visuals.calm"
        onToggled: on => card.put("calm", on)
    }
}
