pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// InkBackdropCard — THEME › INK: the moving ink behind panels, the pointer trail and the overview's own ink.
CustomizerCard {
    title: "Ink backdrop"
    badge: String((ShellState.layout || {}).inkBackdrop || "ribbons").toUpperCase()
    searchWords: "dark room cards super tab flowy pointer particles shader workspace overview ink"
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
    CustomizerPicker {
        showLabel: true
        label: qsTr("Workspace overview")
        settingFile: "layout"
        settingPath: "overviewLook"
        options: [
            { v: "room", t: "DARK ROOM", hint: "Your windows hang in depth, the wallpaper goes dark" },
            { v: "canvas", t: "CARDS", hint: "Every workspace as a card around a line of ink" }
        ]
        current: (ShellState.layout || {}).overviewLook || "room"
        onChose: v => ShellState.set("layout", "overviewLook", v)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Ink in the workspace overview")
        settingFile: "layout"
        settingPath: "overviewInk"
        options: [ { v: "off", t: "OFF" }, { v: "subtle", t: "SUBTLE" }, { v: "full", t: "FULL" } ]
        current: (ShellState.layout || {}).overviewInk || "full"
        onChose: v => ShellState.set("layout", "overviewInk", v)
    }
}
