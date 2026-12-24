pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// InkBackdropCard — DESKTOP › BACKDROPS: flowy ink backdrop, pointer particles and the living glyph.
CustomizerCard {
    // Backdrop and resting glyph are independent of Arrival reactions.
    title: "Ink backdrop"
    badge: String((ShellState.layout || {}).inkBackdrop || "ribbons").toUpperCase()
    searchWords: "flowy pointer particles living glyph shader"
    description: "Moving ink behind the control center, notes, search and the workspace overview."
    InkOffNote {}
    CustomizerFlowPicker {
        showLabel: true
        label: qsTr("Ink backdrop")
        settingFile: "layout"
        settingPath: "inkBackdrop"
        options: [
            { v: "ribbons",  t: "RIBBONS",  hint: "Four twisting stippled silk ribbons" },
            { v: "sea",      t: "SEA",      hint: "Perspective dot ocean under horizon stars" },
            { v: "threads",  t: "THREADS",  hint: "Combed dotted wind streams" },
            { v: "aurora",   t: "AURORA",   hint: "Curtains of northern light filaments" },
            { v: "contours", t: "CONTOURS", hint: "Slow map-like lines" },
            { v: "vortex",   t: "CURRENTS", hint: "Slow swirls and drifting specks" },
            { v: "off",      t: "OFF",      hint: "Plain dark glass, nothing moves" }
        ]
        current: (ShellState.layout || {}).inkBackdrop || "ribbons"
        onChose: v => ShellState.set("layout", "inkBackdrop", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Ink trail behind the pointer")
        settingFile: "layout"
        settingPath: "pointerInk"
        options: [
            { v: "off", t: "OFF", hint: "No trailing pointer dust" },
            { v: "subtle", t: "SUBTLE", hint: "A faint trail behind the pointer" },
            { v: "lively", t: "LIVELY", hint: "A stronger trail, and the ink parts around the pointer" }
        ]
        current: (ShellState.layout || {}).pointerInk || "subtle"
        onChose: v => ShellState.set("layout", "pointerInk", v)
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
