pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

CustomizerCard {
    title: qsTr("Arrival Core")
    badge: ArrivalCore.mode.toUpperCase()
    description: qsTr("Applies to ink rings across the shell. Scroll the clock ring to preview a shape. Hold it to gather ink, then release.")
    CustomizerFlowPicker {
        label: qsTr("Arrival mode")
        settingFile: "layout"
        settingPath: "arrivalMode"
        options: [
            { v: "ambient", t: qsTr("AMBIENT"), hint: qsTr("Evolve with the time of day") },
            { v: "reactive", t: qsTr("REACTIVE"), hint: qsTr("Respond to music, notifications, transfers and system status") },
            { v: "conscious", t: qsTr("CONSCIOUS"), hint: qsTr("Show Herdr agent activity and requests") },
            { v: "hybrid", t: qsTr("HYBRID"), hint: qsTr("Combine ambient, desktop and agent reactions") }
        ]
        current: ArrivalCore.mode
        onChose: v => ShellState.set("layout", "arrivalMode", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        label: qsTr("Reaction intensity")
        settingFile: "layout"
        settingPath: "arrivalIntensity"
        from: 0; to: 1; step: 0.05
        value: ArrivalCore.intensity
        onMoved: v => ShellState.set("layout", "arrivalIntensity", v)
    }
}
