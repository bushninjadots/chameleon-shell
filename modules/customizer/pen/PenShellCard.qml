pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer

// PenShellCard — the themed-shell layout keys from the sandbox (Layout: bar style, Material: skin + CRT, the corner
// reactor, the desk HUD). Every write is a risky one: the 10 s auto-revert catches a bar style that hides the bar.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var lay: ShellState.layout || ({})
    readonly property var reactor: card.lay.reactor || ({})
    readonly property var desk: card.lay.deskWidgets || ({})
    function put(label, path, v) { card.ctx.risky(label, () => ShellState.set("layout", path, v)) }

    title: "Desktop & skin"
    badge: "SKIN " + String(card.lay.skin || "none").toUpperCase()
    description: "Desktop widgets, the corner reactor and the CRT overlay. The bar itself is in BAR › Surface; the skin follows it (ADVANCED shows an override). Faultline skin: windows press into the Faultline wallpaper."

    // the skin follows BAR › SURFACE; this override only matters when mixing a skin with another bar style
    CustomizerLabel { visible: Ui.settingsAdvanced; text: "SKIN OVERRIDE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        visible: Ui.settingsAdvanced
        options: [ { v: "none", t: "NONE" }, { v: "cyber", t: "CYBER" }, { v: "relay", t: "RELAY" },
                   { v: "daybreak", t: "DAYBREAK" }, { v: "faultline", t: "FAULTLINE" } ]
        current: card.lay.skin || "none"
        onChose: v => card.put("Skin " + String(v).toUpperCase(), "skin", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        enabled: card.lay.skin === "cyber"
        opacity: enabled ? 1 : 0.5
        label: "CRT intensity"
        from: 0; to: 1; step: 0.01
        value: Number(card.lay.crt) || 0
        onMoved: v => card.put("CRT intensity", "crt", Math.round(v * 100) / 100)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Desk HUD"
        checked: card.lay.deskHud === true
        onToggled: on => card.put(on ? "Desk HUD on" : "Desk HUD off", "deskHud", on)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        enabled: card.lay.deskHud !== true          // the Relay desk HUD replaces the plain widgets
        opacity: enabled ? 1 : 0.5
        label: "Desk clock & widgets"
        checked: card.desk.enabled === true
        onToggled: on => card.put(on ? "Desk widgets on" : "Desk widgets off", "deskWidgets.enabled", on)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.desk.enabled === true && card.lay.deskHud !== true
        settingFile: "layout"; settingPath: "deskWidgets.x"
        label: "Desk widgets X"
        from: 0; to: 1200; step: 4
        value: Number(card.desk.x) || 64
        onMoved: v => card.put("Desk widgets X", "deskWidgets.x", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.desk.enabled === true && card.lay.deskHud !== true
        settingFile: "layout"; settingPath: "deskWidgets.y"
        label: "Desk widgets Y"
        from: 0; to: 900; step: 4
        value: Number(card.desk.y) || 120
        onMoved: v => card.put("Desk widgets Y", "deskWidgets.y", Math.round(v))
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Corner reactor"
        checked: card.reactor.enabled === true
        onToggled: on => card.put(on ? "Corner reactor on" : "Corner reactor off", "reactor.enabled", on)
    }
    CustomizerPicker {
        enabled: card.reactor.enabled === true
        opacity: enabled ? 1 : 0.5
        options: [ { v: "top-left", t: "TOP L" }, { v: "top-right", t: "TOP R" },
                   { v: "bottom-left", t: "BOTTOM L" }, { v: "bottom-right", t: "BOTTOM R" } ]
        current: card.reactor.corner || "bottom-left"
        onChose: v => card.put("Reactor corner", "reactor.corner", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        enabled: card.reactor.enabled === true
        opacity: enabled ? 1 : 0.5
        label: "Reactor size"
        from: 160; to: 340; step: 2
        value: Number(card.reactor.size) || 230
        onMoved: v => card.put("Reactor size", "reactor.size", Math.round(v))
    }
}
