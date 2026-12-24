pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

CustomizerCard {
    title: qsTr("Ink ring")
    badge: ({ ambient: "TIME OF DAY", reactive: "DESKTOP", conscious: "AI AGENTS", hybrid: "EVERYTHING" })[ArrivalCore.mode] || ArrivalCore.mode.toUpperCase()
    searchWords: "arrival core ambient reactive conscious hybrid orb"
    description: qsTr("The ring of ink around the clock and in other panels, and what it reacts to. Scroll on the clock's ring to see other shapes.")
    InkOffNote {}
    CustomizerFlowPicker {
        showLabel: true
        label: qsTr("Ring reacts to")
        settingFile: "layout"
        settingPath: "arrivalMode"
        options: [
            { v: "ambient", t: qsTr("TIME OF DAY"), hint: qsTr("Evolve with the time of day") },
            { v: "reactive", t: qsTr("DESKTOP"), hint: qsTr("Respond to music, notifications, transfers and system status") },
            { v: "conscious", t: qsTr("AI AGENTS"), hint: qsTr("Show Herdr agent activity and requests") },
            { v: "hybrid", t: qsTr("EVERYTHING"), hint: qsTr("Combine ambient, desktop and agent reactions") }
        ]
        current: ArrivalCore.mode
        onChose: v => ShellState.set("layout", "arrivalMode", v)
    }
    CustomizerSlider {
        Layout.fillWidth: true
        label: qsTr("Reaction strength")
        settingFile: "layout"
        settingPath: "arrivalIntensity"
        from: 0; to: 1; step: 0.05
        value: ArrivalCore.intensity
        onMoved: v => ShellState.set("layout", "arrivalIntensity", v)
    }
}
