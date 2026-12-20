pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// LauncherCard — PANELS › LAUNCHER: launcher style, AppImage registration, Silk backdrop.
CustomizerCard {
    title: "Launcher"
    badge: String((ShellState.layout || {}).launcherStyle || "inkform").toUpperCase()
    description: "Choose between the compact Classic list and the Inkform living-ink launcher. All apps, clipboard, commands, Lens and web actions work in both."
    CustomizerPicker {
        label: qsTr("Launcher style")
        settingFile: "layout"
        settingPath: "launcherStyle"
        options: [ { v: "classic", t: "CLASSIC" }, { v: "inkform", t: "INKFORM" } ]
        current: (ShellState.layout || {}).launcherStyle || "inkform"
        onChose: v => ShellState.set("layout", "launcherStyle", v)
    }
    CustomizerLabel {
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("Automatically register executable AppImages (optional)")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerPicker {
        label: qsTr("AppImage registration")
        settingFile: "layout"
        settingPath: "appImageAutoRegister"
        options: [ { v: false, t: "OFF", hint: "Do not automatically register local AppImages" }, { v: true, t: "ON", hint: "Register already executable AppImages from application folders" } ]
        current: (ShellState.layout || {}).appImageAutoRegister === true
        onChose: v => ShellState.set("layout", "appImageAutoRegister", v === true)
    }
    CustomizerLabel {
        visible: (ShellState.layout || {}).appImageAutoRegister === true && AppCatalog.appImageSyncStatus.length > 0
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: AppCatalog.appImageSyncStatus; color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
    }
    CustomizerLabel {                        // pickers show no label of their own: each OFF/ON row gets a caption
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("Retry failed translations with MyMemory (sends the text to an online service)")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerPicker {
        label: qsTr("Retry failed translations with MyMemory")
        settingFile: "layout"; settingPath: "translationMyMemory"
        options: [{ v: false, t: qsTr("OFF") }, { v: true, t: qsTr("ON") }]
        current: ShellState.layout.translationMyMemory === true
        onChose: v => ShellState.set("layout", "translationMyMemory", v === true)
    }
    CustomizerLabel {
        visible: ((ShellState.layout || {}).launcherStyle || "inkform") !== "inkform"
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("Silk is available with Inkform only; your saved selection is retained.")
        color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
    }
    CustomizerLabel {
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: qsTr("Silk backdrop behind the launcher (SILK + MUSIC moves with the music)")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
    }
    CustomizerPicker {
        visible: true
        unavailableReason: ((ShellState.layout || {}).launcherStyle || "inkform") === "inkform" ? "" : qsTr("Choose the Inkform launcher to enable Silk.")
        label: qsTr("Silk backdrop")
        settingFile: "layout"
        settingPath: "launcherSilk"
        options: [ { v: "off", t: "OFF" }, { v: "on", t: "SILK" }, { v: "music", t: "SILK + MUSIC" } ]
        current: (ShellState.layout || {}).launcherSilk || "on"
        onChose: v => ShellState.set("layout", "launcherSilk", v)
    }
}
