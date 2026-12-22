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
    function put(label, path, v) { card.ctx.risky(label, () => ShellState.set("layout", path, v)) }

    title: "Music dial & skin"
    badge: "SKIN " + String(card.lay.skin || "none").toUpperCase()
    description: "The corner music dial: drag its ring or scroll to seek, click it to open its bar, middle-click to play or pause, right-click to customize. Music bar (below) picks its blocks and length. The skin follows BAR › LAYOUT › Bar style (ADVANCED shows an override)."

    // the skin follows Bar style (BAR › LAYOUT); this override only matters when mixing a skin with another bar style
    CustomizerLabel { visible: Ui.settingsAdvanced; text: "SKIN OVERRIDE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Skin override")
        visible: Ui.settingsAdvanced
        options: [ { v: "none", t: "NONE" }, { v: "relay", t: "RELAY" }, { v: "faultline", t: "FAULTLINE" } ]
        current: card.lay.skin || "none"
        onChose: v => card.put("Skin " + String(v).toUpperCase(), "skin", v)
    }
    TacticalToggle {
        settingsRow: true
        Layout.fillWidth: true
        label: "Corner music dial"
        checked: card.reactor.enabled === true
        onToggled: on => card.put(on ? "Corner reactor on" : "Corner reactor off", "reactor.enabled", on)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Music dial corner")
        enabled: card.reactor.enabled === true
        opacity: enabled ? 1 : 0.5
        options: [ { v: "top-left", t: "TOP LEFT" }, { v: "top-right", t: "TOP RIGHT" },
                   { v: "bottom-left", t: "BOTTOM LEFT" }, { v: "bottom-right", t: "BOTTOM RIGHT" } ]
        current: card.reactor.corner || "bottom-left"
        onChose: v => card.put("Reactor corner", "reactor.corner", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Music bar opens on")
        enabled: card.reactor.enabled === true
        opacity: enabled ? 1 : 0.5
        options: [ { v: "click", t: "CLICK" }, { v: "hover+click", t: "HOVER OR CLICK" } ]
        current: card.reactor.trigger || "click"
        onChose: v => card.put("Reactor trigger", "reactor.trigger", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Dial face")
        enabled: card.reactor.enabled === true
        opacity: enabled ? 1 : 0.5
        options: [ { v: "monolith", t: "INK RING" }, { v: "hud", t: "GAUGE" }, { v: "vinyl", t: "RECORD" } ]
        current: card.reactor.dial || "monolith"
        onChose: v => card.put("Dial face", "reactor.dial", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        enabled: card.reactor.enabled === true
        opacity: enabled ? 1 : 0.5
        label: "Dial size"
        from: 100; to: 300; step: 2; unit: "px"; displayScale: 1
        value: Number(card.reactor.size) || 150
        onMoved: v => card.put("Reactor size", "reactor.size", Math.round(v))
    }
}
