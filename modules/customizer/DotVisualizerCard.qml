pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

CustomizerCard {
    id: card
    title: "Bar dots"
    description: "Dots appear inside the bar while audio is playing. Enable either bar or both."
    property string edge: "top"
    readonly property string path: "dotVisualizer." + edge + "."
    readonly property var config: ShellState.geometry.dotVisualizer?.[edge] || ({})
    readonly property bool on: config.dotEnabled !== false

    function write(key, value) { ShellState.set("geometry", path + key, value) }

    CustomizerPicker {
        options: [{ v: "top", t: "TOP BAR" }, { v: "bottom", t: "BOTTOM BAR" }]
        current: card.edge
        onChose: value => card.edge = value
    }
    TacticalToggle {
        settingsRow: true
        label: "Dot visualiser"
        checked: card.on
        onToggled: value => card.write("dotEnabled", value)
    }
    RowLayout {
        Layout.fillWidth: true
        enabled: card.on
        TacticalToggle {
            settingsRow: true
            label: "Mouse response"
            checked: card.config.dotPointer !== false
            onToggled: value => card.write("dotPointer", value)
        }
        TacticalToggle {
            settingsRow: true
            label: "Flip edge"
            checked: card.config.dotFlip === true
            onToggled: value => card.write("dotFlip", value)
        }
    }
    CustomizerSlider {
        id: intensitySlider
        enabled: card.on
        Layout.fillWidth: true
        label: "Dot intensity"
        from: 0; to: 1
        value: card.config.dotIntensity ?? 0.65
        onMoved: value => card.write("dotIntensity", value)
    }
    // the sliders adopt the path their last write touched; switching bars must drop that, or ↺
    // would reset the other bar's dot intensity while this one is on screen
    onEdgeChanged: { intensitySlider.settingFile = ""; intensitySlider.settingPath = "" }
}
