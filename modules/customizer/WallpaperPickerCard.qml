pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../wallpaper/views/WallViewSchema.js" as WVS

// WallpaperPickerCard — DESKTOP › WALLPAPER: which picker opens, its style and its view.
CustomizerCard {
    id: wpCard
    title: "Wallpaper picker"
    readonly property bool bigStyle: ((ShellState.layout || {}).wallpaperStyle || "inkplate") === "inkplate"
    readonly property string pickerNow: (ShellState.layout || {}).wallpaperPicker || "skwd"
    badge: pickerNow === "chameleon" ? ("CHAMELEON · " + (wpCard.bigStyle ? qsTr("FULL SCREEN") : qsTr("BOTTOM STRIP"))) : "SKWD-WALL"
    description: "Choose what opens from Super+W and Chameleon’s wallpaper buttons."
    CustomizerPicker {
        label: qsTr("Wallpaper picker")
        settingFile: "layout"
        settingPath: "wallpaperPicker"
        options: [ { v: "skwd", t: "SKWD-WALL" }, { v: "chameleon", t: "CHAMELEON" } ]
        current: wpCard.pickerNow
        onChose: v => ShellState.set("layout", "wallpaperPicker", v)
    }
    CustomizerLabel {
        visible: wpCard.pickerNow !== "chameleon" || !wpCard.bigStyle
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: wpCard.pickerNow !== "chameleon" ? qsTr("Chameleon-specific options require the Chameleon picker.") : qsTr("Switcher views belong to the full screen style.")
        color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
    }
    CustomizerPicker {
        showLabel: true
        visible: true
        unavailableReason: wpCard.pickerNow === "chameleon" ? "" : qsTr("Choose the Chameleon wallpaper picker first.")
        label: qsTr("Switcher style")
        settingFile: "layout"
        settingPath: "wallpaperStyle"
        options: [ { v: "classic", t: "BOTTOM STRIP" }, { v: "inkplate", t: "FULL SCREEN" } ]
        current: (ShellState.layout || {}).wallpaperStyle || "inkplate"
        onChose: v => ShellState.set("layout", "wallpaperStyle", v)
    }
    CustomizerPicker {
        showLabel: true
        visible: true
        unavailableReason: wpCard.pickerNow !== "chameleon" ? qsTr("Choose the Chameleon wallpaper picker first.") : !wpCard.bigStyle ? qsTr("Choose the full screen style first.") : ""
        label: qsTr("Switcher view")
        settingFile: "layout"
        settingPath: "wallView"
        options: WVS.MODES.map(m => ({ v: m, t: WVS.MODE_META[m].label.toUpperCase() }))
        current: (ShellState.layout || {}).wallView || "darkroom"
        onChose: v => ShellState.set("layout", "wallView", v)
    }
}
