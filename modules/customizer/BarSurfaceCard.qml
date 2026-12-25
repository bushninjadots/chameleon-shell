pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../PenBar.js" as PenBar
import "../../services/state/StateHelpers.js" as StateHelpers

// BarSurfaceCard — BAR › LAYOUT: which bar is on screen (classic, or one of the themed rails) and, for a themed rail,
// its geometry (layout.penBar via modules/PenBar.js). The skin follows the style; STYLE keeps an advanced override.
// Every write is risky: the 10 s auto-revert catches a style that hides the bar.
CustomizerCard {
    id: card
    required property var ctx
    readonly property var lay: ShellState.layout || ({})
    readonly property string barStyle: card.lay.barStyle || "classic"
    readonly property bool themedBar: card.barStyle !== "classic"
    readonly property var barLook: PenBar.look(card.barStyle)
    readonly property var barGeo: PenBar.resolve(card.lay, card.barStyle)
    function put(label, path, v) { card.ctx.risky(label, () => ShellState.set("layout", path, v)) }
    // the themed rails replace the classic top bar, so the two never stack; the skin follows the style
    function setStyle(v) {
        card.ctx.risky("Bar style " + String(v).toUpperCase(), () => {
            const was = ShellState.clone(ShellState.layout)
            ShellState.set("layout", "barStyle", v)
            ShellState.set("layout", "skin", v === "classic" ? "none" : v)
            ShellState.set("layout", "bars.top.enabled", v === "classic")
            ShellState.editLayout(L => StateHelpers.carryGames(L, was))   // the gamepad and the radio come along
        })
    }

    title: "Bar style"
    badge: card.themedBar ? card.barStyle.toUpperCase() + " · " + String(card.barGeo.edge).toUpperCase() : "CLASSIC"
    description: card.themedBar
        ? "This bar comes with its own modules. You can change its edge, thickness, distance and length. Pick CLASSIC to go back to your own bar."
        : "CLASSIC is the bar you set up yourself below. RELAY and FAULTLINE are finished bars that take its place."

    CustomizerPicker {
        showLabel: true
        label: qsTr("Bar style")
        settingFile: "layout"; settingPath: "barStyle"
        options: [ { v: "classic", t: "CLASSIC" }, { v: "relay", t: "RELAY" }, { v: "faultline", t: "FAULTLINE" } ]
        current: card.barStyle
        onChose: v => card.setStyle(v)
        // the style is one unit (barStyle + skin + bars.top.enabled): reset through setStyle so the ↺ cannot leave a
        // classic style with a themed skin and a hidden top bar
        resetAction: () => card.setStyle("classic")
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Bar edge")
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.edge"
        options: PenBar.edgesFor(card.barStyle).map(e => ({ v: e, t: e.toUpperCase() }))
        current: card.barGeo.edge
        onChose: v => card.put("Bar edge " + String(v).toUpperCase(), "penBar.edge", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.height"
        label: "Thickness"
        from: card.barLook.min; to: card.barLook.max; step: 1; unit: "px"; displayScale: 1
        value: card.barGeo.height
        onMoved: v => card.put("Bar thickness", "penBar.height", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.inset"
        label: "Distance from the edge"
        from: 0; to: 64; step: 1; unit: "px"; displayScale: 1
        value: card.barGeo.inset
        onMoved: v => card.put("Bar inset", "penBar.inset", Math.round(v))
    }
    CustomizerSlider {
        Layout.fillWidth: true
        visible: card.themedBar
        settingFile: "layout"; settingPath: "penBar.length"
        label: "Length"
        from: 0.3; to: 1; step: 0.01
        value: card.barGeo.length
        onMoved: v => card.put("Bar length", "penBar.length", Math.round(v * 100) / 100)
    }
}
