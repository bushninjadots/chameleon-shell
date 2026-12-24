pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ArrivalCard — THEME › INK: the ink ring around the clock: its shape, and what it reacts to.
CustomizerCard {
    title: qsTr("Ink ring")
    badge: ({ ambient: "TIME OF DAY", reactive: "DESKTOP", conscious: "AI AGENTS", hybrid: "EVERYTHING" })[ArrivalCore.mode] || ArrivalCore.mode.toUpperCase()
    searchWords: "arrival core ambient reactive conscious hybrid orb living glyph"
    description: qsTr("The ring of ink around the clock and in other panels, and what it reacts to. Scrolling on the clock's ring changes its shape too.")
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
    CustomizerFlowPicker {
        showLabel: true
        label: qsTr("Shape of the ink ring")
        settingFile: "layout"
        settingPath: "inkGlyph"
        options: [
            { v: "morph", t: "MORPH", hint: "Blend between all eleven forms" },
            { v: "crescent", t: "CRESCENT", hint: "Wide open crescent with fine tips" },
            { v: "halo", t: "HALO", hint: "Closed ink ring" },
            { v: "eclipse", t: "ECLIPSE", hint: "Opposing arcs on offset orbits" },
            { v: "trilobe", t: "TRILOBE", hint: "Three rounded lobes" },
            { v: "spiral", t: "SPIRAL", hint: "Two-turn brush spiral" },
            { v: "fracture", t: "FRACTURE", hint: "Seven broken ink arcs" },
            { v: "bloom", t: "BLOOM", hint: "Nine swept petals" },
            { v: "vortex", t: "VORTEX", hint: "Three curling blades" },
            { v: "binary", t: "BINARY", hint: "Interlocked elliptical rings" },
            { v: "logogram", t: "LOGOGRAM", hint: "Forked brush mark inside a broken seal" },
            { v: "nebula", t: "NEBULA", hint: "Broken belt of drifting ink grains" }
        ]
        current: (ShellState.layout || {}).inkGlyph || "morph"
        onChose: v => ShellState.set("layout", "inkGlyph", v)
    }
}
