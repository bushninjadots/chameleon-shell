pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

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
    TacticalToggle {
        settingsRow: true
        label: qsTr("Automatically register executable AppImages")
        settingFile: "layout"; settingPath: "appImageAutoRegister"
        checked: (ShellState.layout || {}).appImageAutoRegister === true
        onToggled: on => ShellState.set("layout", "appImageAutoRegister", on)
    }
    CustomizerLabel {
        visible: (ShellState.layout || {}).appImageAutoRegister === true && AppCatalog.appImageSyncStatus.length > 0
        Layout.fillWidth: true; wrapMode: Text.Wrap
        text: AppCatalog.appImageSyncStatus; color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Retry failed translations with MyMemory (sends the text to an online service)")
        settingFile: "layout"; settingPath: "translationMyMemory"
        checked: ShellState.layout.translationMyMemory === true
        onToggled: on => ShellState.set("layout", "translationMyMemory", on)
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
