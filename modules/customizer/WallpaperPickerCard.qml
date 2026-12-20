pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// WallpaperPickerCard — DESKTOP › WALLPAPER: which picker opens, wallpaper style and browser layout.
CustomizerCard {
    id: wpCard
    title: "Wallpaper picker"
    readonly property string pickerNow: (ShellState.layout || {}).wallpaperPicker || "skwd"
    badge: pickerNow === "chameleon" ? ("CHAMELEON · " + String((ShellState.layout || {}).wallpaperStyle || "inkplate").toUpperCase()) : "SKWD-WALL"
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
        visible: wpCard.pickerNow !== "chameleon" || ((ShellState.layout || {}).wallpaperStyle || "inkplate") !== "inkplate"
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: wpCard.pickerNow !== "chameleon" ? qsTr("Chameleon-specific options require the Chameleon picker.") : qsTr("Browser layouts require Inkplate.")
        color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
    }
    CustomizerPicker {
        showLabel: true
        visible: true
        unavailableReason: wpCard.pickerNow === "chameleon" ? "" : qsTr("Choose the Chameleon wallpaper picker first.")
        label: qsTr("Wallpaper style")
        settingFile: "layout"
        settingPath: "wallpaperStyle"
        options: [ { v: "classic", t: "CLASSIC" }, { v: "inkplate", t: "INKPLATE" } ]
        current: (ShellState.layout || {}).wallpaperStyle || "inkplate"
        onChose: v => ShellState.set("layout", "wallpaperStyle", v)
    }
    CustomizerPicker {
        showLabel: true
        visible: true
        unavailableReason: wpCard.pickerNow !== "chameleon" ? qsTr("Choose the Chameleon wallpaper picker first.") : ((ShellState.layout || {}).wallpaperStyle || "inkplate") !== "inkplate" ? qsTr("Choose Inkplate to customize its browser layout.") : ""
        label: qsTr("Browser layout")
        settingFile: "layout"
        settingPath: "wallView"
        options: [
            { v: "darkroom", t: "DARKROOM" }, { v: "slices", t: "SLICES" },
            { v: "depth", t: "DEPTH" }, { v: "hex", t: "HEX" },
            { v: "wall", t: "WALL" }, { v: "sandy", t: "SANDY" },
            { v: "hand", t: "HAND" }, { v: "collection", t: "COLLECTION" }
        ]
        current: (ShellState.layout || {}).wallView || "darkroom"
        onChose: v => ShellState.set("layout", "wallView", v)
    }
}
