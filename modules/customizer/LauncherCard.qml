pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// LauncherCard — PANELS › LAUNCHER: launcher style, AppImage registration, Silk backdrop.
CustomizerCard {
    title: "Launcher"
    badge: String((ShellState.layout || {}).launcherStyle || "inkform").toUpperCase()
    searchWords: "silk appimage search transparent clear background"
    description: "CLASSIC is a compact list, INKFORM is drawn in ink. Both find apps, clipboard, commands and the web."
    CustomizerPicker {
        showLabel: true
        label: qsTr("Launcher style")
        settingFile: "layout"
        settingPath: "launcherStyle"
        options: [ { v: "classic", t: "CLASSIC" }, { v: "inkform", t: "INKFORM" } ]
        current: (ShellState.layout || {}).launcherStyle || "inkform"
        onChose: v => ShellState.set("layout", "launcherStyle", v)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Add AppImages to the launcher by themselves")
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
        text: qsTr("The silk needs the INKFORM launcher. Your choice is kept for when you go back to it.")
        color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
    }
    CustomizerPicker {
        showLabel: true
        unavailableReason: ((ShellState.layout || {}).launcherStyle || "inkform") === "inkform" ? "" : qsTr("Choose the Inkform launcher first.")
        label: qsTr("Behind the launcher")
        settingFile: "layout"
        settingPath: "launcherBackdrop"
        options: [ { v: "backdrop", t: "DIMMED" }, { v: "transparent", t: "CLEAR" } ]
        current: (ShellState.layout || {}).launcherBackdrop || "backdrop"
        onChose: v => ShellState.set("layout", "launcherBackdrop", v)
    }
    InkOffNote { visible: InkLevel.off && ((ShellState.layout || {}).launcherStyle || "inkform") === "inkform" }
    CustomizerPicker {
        showLabel: true
        unavailableReason: ((ShellState.layout || {}).launcherStyle || "inkform") === "inkform" ? "" : qsTr("Choose the Inkform launcher to enable Silk.")
        label: qsTr("Silk behind the launcher")
        settingFile: "layout"
        settingPath: "launcherSilk"
        options: [ { v: "off", t: "OFF" }, { v: "on", t: "SILK" }, { v: "music", t: "SILK, MOVES WITH MUSIC" } ]
        current: (ShellState.layout || {}).launcherSilk || "on"
        onChose: v => ShellState.set("layout", "launcherSilk", v)
    }
}
