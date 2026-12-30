pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer

// PenShellCard — the skin override. The skin follows BAR › LAYOUT › Bar style; this only matters when mixing a skin with
// another bar style. It changes colours and lines only, never which bar shows.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var lay: ShellState.layout || ({})
    
    visible: Ui.settingsAdvanced
    title: "Skin"
    open: false
    badge: String(card.lay.skin || "none").toUpperCase()
    description: "The skin normally follows Bar style. Override it here to mix a skin with another bar."

    CustomizerPicker {
        label: qsTr("Skin override")
        options: [ { v: "none", t: "NONE" }, { v: "relay", t: "RELAY" } ]
        current: card.lay.skin || "none"
        onChose: v => ShellState.set("layout", "skin", v)
    }
}
