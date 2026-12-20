pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// InkBackdropCard — DESKTOP › BACKDROPS: flowy ink backdrop, pointer particles and the living glyph.
CustomizerCard {
    // Backdrop and resting glyph are independent of Arrival reactions.
    title: "Flowy ink backdrop"
    badge: String((ShellState.layout || {}).inkBackdrop || "ribbons").toUpperCase()
    description: "GPU living-ink shader behind Control Center, Notes, Search, Setups, and Overview."
    CustomizerFlowPicker {
        label: qsTr("Flowy ink backdrop")
        settingFile: "layout"
        settingPath: "inkBackdrop"
        options: [
            { v: "ribbons",  t: "RIBBONS",  hint: "Four twisting stippled silk ribbons" },
            { v: "sea",      t: "SEA",      hint: "Perspective dot ocean under horizon stars" },
            { v: "threads",  t: "THREADS",  hint: "Combed dotted wind streams" },
            { v: "aurora",   t: "AURORA",   hint: "Curtains of northern light filaments" },
            { v: "contours", t: "CONTOURS", hint: "Breathing topographic liquid-ink isolines" },
            { v: "vortex",   t: "CURRENTS", hint: "Domain-warped calligraphy eddies & motes" },
            { v: "off",      t: "OFF",      hint: "Clean smoked glass with zero backdrop motion" }
        ]
        current: (ShellState.layout || {}).inkBackdrop || "ribbons"
        onChose: v => ShellState.set("layout", "inkBackdrop", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Pointer particles")
        settingFile: "layout"
        settingPath: "pointerInk"
        options: [
            { v: "off", t: "OFF", hint: "No trailing pointer dust" },
            { v: "subtle", t: "SUBTLE", hint: "Delicate whisper trail on hover & sweeps" },
            { v: "lively", t: "LIVELY", hint: "Richer calligraphy wake & stronger shader parting" }
        ]
        current: (ShellState.layout || {}).pointerInk || "subtle"
        onChose: v => ShellState.set("layout", "pointerInk", v)
    }
    CustomizerFlowPicker {
        showLabel: true
        label: qsTr("Living glyph shape")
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
