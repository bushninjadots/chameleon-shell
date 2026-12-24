pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// BottomBarCard — BAR › LAYOUT: the optional bottom bar (ruler, frameless, islands, dock, notch).
CustomizerCard {
    id: botCard
    required property var tab
    Layout.fillWidth: true
    title: "Bottom bar"
    advanced: true
    visible: botCard.tab.classicBar && Ui.settingsAdvanced   // replaces the card's own advanced gate
    description: "FRAMELESS puts modules directly on the wallpaper. RULER is a thin strip with marks, and DOCK fills the whole edge."
    badge: botCard.tab.bottomVisible ? botCard.tab.bottomConfig.mode.toUpperCase() : "OFF"
    CustomizerPicker {
        showLabel: true
        label: qsTr("Bottom bar shape")
        settingFile: "layout"; settingPath: "bars.bottom.mode"
        options: [ { v: "off", t: "OFF" }, { v: "ruler", t: "RULER" }, { v: "frameless", t: "FRAMELESS" }, { v: "islands", t: "ISLANDS" }, { v: "dock", t: "DOCK" }, { v: "notched", t: "NOTCH" } ]
        current: botCard.tab.bottomVisible ? botCard.tab.bottomConfig.mode : "off"
        onChose: v => botCard.tab.setBottomMode(v)
        // mode + enabled travel together ("off" also disables the bar)
        resetAction: () => botCard.tab.setBottomMode("off")
    }
    BarAppearance {
        barId: "bottom"
        frameless: botCard.tab.bottomMetrics.shape === "frameless"
        single: botCard.tab.bottomMetrics.single
        visible: botCard.tab.bottomVisible && botCard.tab.bottomConfig.mode !== "ruler"
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Bottom bar edge placement")
        visible: botCard.tab.bottomVisible && botCard.tab.bottomConfig.mode !== "ruler"
        enabled: !ShellState.barInFrame("bottom")
        options: [ { v: "floating", t: "FLOATING" }, { v: "flush", t: "ON THE EDGE" }, { v: "center-flush", t: "CENTRE NOTCH" } ]
        current: botCard.tab.bottomMetrics.attach
        onChose: v => ShellState.set("layout", "bars.bottom.attach", v)
    }
    RowLayout {
        visible: botCard.tab.bottomVisible
        Layout.fillWidth: true; spacing: 8
        CustomizerSlider { Layout.fillWidth: true; label: "Height"; from: botCard.tab.bottomConfig.mode === "dock" ? 26 : 18; to: botCard.tab.bottomConfig.mode === "ruler" ? 28 : 46; step: 1; unit: "px"; displayScale: 1
                           value: botCard.tab.bottomMetrics.height; onMoved: v => ShellState.set("layout", "bars.bottom.height", v) }
        CustomizerSlider { Layout.fillWidth: true; label: "Gap around the bar"; enabled: botCard.tab.bottomConfig.mode !== "ruler" && ShellState.frameModeOf("bottom") !== "fused"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                           value: ShellState.bar("bottom").gapsOut !== undefined ? Number(ShellState.bar("bottom").gapsOut) : 6; onMoved: v => ShellState.set("layout", "bars.bottom.gapsOut", v) }
    }
}
