pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer
import "../../PenBar.js" as PenBar

// PenShellCard — the themed-shell layout keys from the sandbox (Layout: bar style, Material: skin + CRT, the corner
// reactor, the desk HUD). Every write is a risky one: the 10 s auto-revert catches a bar style that hides the bar.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var lay: ShellState.layout || ({})
    readonly property var reactor: card.lay.reactor || ({})
    readonly property string barStyle: card.lay.barStyle || "classic"
    readonly property bool themedBar: card.barStyle !== "classic"
    readonly property var barLook: PenBar.look(card.barStyle)
    readonly property var barGeo: PenBar.resolve(card.lay, card.barStyle)
    readonly property var desk: card.lay.deskWidgets || ({})
    function put(label, path, v) { card.ctx.risky(label, () => ShellState.set("layout", path, v)) }

    title: "Themed shell"
    badge: String(card.lay.barStyle || "classic").toUpperCase() + " · " + String(card.lay.skin || "none").toUpperCase()
    description: "Themed bars replace the classic top bar; Classic brings it back. Edge, thickness, inset and length shape the themed bar (reset = the look's own). Faultline skin: windows press into the Faultline wallpaper. CRT applies to the Cyber skin."

    CustomizerLabel { text: "BAR STYLE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        options: [ { v: "classic", t: "CLASSIC" }, { v: "cyber", t: "CYBER RAIL" }, { v: "relay", t: "RELAY" },
                   { v: "daybreak", t: "DAYBREAK" }, { v: "faultline", t: "FAULTLINE" } ]
        current: card.lay.barStyle || "classic"
        // the themed rails replace the classic top bar, so the two never stack; CLASSIC brings the top bar back
        onChose: v => card.ctx.risky("Bar style " + String(v).toUpperCase(), () => {
            ShellState.set("layout", "barStyle", v)
            ShellState.set("layout", "bars.top.enabled", v === "classic")
        })
    }
    CustomizerLabel { text: "SKIN"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        options: [ { v: "none", t: "NONE" }, { v: "cyber", t: "CYBER" }, { v: "relay", t: "RELAY" },
                   { v: "daybreak", t: "DAYBREAK" }, { v: "faultline", t: "FAULTLINE" } ]
        current: card.lay.skin || "none"
        onChose: v => card.put("Skin " + String(v).toUpperCase(), "skin", v)
    }
    CustomizerLabel { text: "WORKSPACE SWITCHER"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        options: [ { v: "overview", t: "OVERVIEW" }, { v: "index", t: "INDEX" } ]
        current: card.lay.switcherStyle || "overview"
        onChose: v => card.put("Switcher " + String(v).toUpperCase(), "switcherStyle", v)
    }
    // themed bar geometry (layout.penBar, modules/PenBar.js): the classic bar keeps its own settings in BAR
    CustomizerLabel { visible: card.themedBar; text: "THEMED BAR EDGE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.edge"
        options: PenBar.edgesFor(card.barStyle).map(e => ({ v: e, t: e.toUpperCase() }))
        current: card.barGeo.edge
        onChose: v => card.put("Themed bar edge " + String(v).toUpperCase(), "penBar.edge", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.height"
        label: "Themed bar thickness"
        from: card.barLook.min; to: card.barLook.max; step: 1
        value: card.barGeo.height
        onMoved: v => card.put("Themed bar thickness", "penBar.height", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.inset"
        label: "Themed bar inset"
        from: 0; to: 64; step: 1
        value: card.barGeo.inset
        onMoved: v => card.put("Themed bar inset", "penBar.inset", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.length"
        label: "Themed bar length"
        from: 0.3; to: 1; step: 0.01
        value: card.barGeo.length
        onMoved: v => card.put("Themed bar length", "penBar.length", Math.round(v * 100) / 100)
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
