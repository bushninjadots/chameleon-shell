pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../bar/ModuleCatalog.js" as Catalog

// NotchBayModules — which modules sit inside one notch bay (SYS.CFG → SHAPE → NOTCH BAYS).
// Chips = modules in this bay (click to take one out, back to the right section).
// + ADD opens every module; picking one MOVES it here from wherever it is (a section or another bay).
ColumnLayout {
    id: bay
    required property var ctx
    required property int bayIndex
    required property var notch
    Layout.fillWidth: true
    spacing: 3
    property bool picking: false
    readonly property var mods: notch && notch.modules ? Array.from(notch.modules) : []
    readonly property real room: Math.min(22, Math.max(0, (Number(notch?.depth) || 0) - 2))

    function edit(fn) {
        const L = fn(ShellState.clone(ShellState.layout))
        ShellState.layout = L
        ShellState.scheduleSave("layout")
    }

    RowLayout {
        Layout.fillWidth: true; spacing: Theme.spaceXs
        CustomizerLabel { text: "MODULES"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerLabel {
            Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; font.pixelSize: Theme.sizeRead
            text: bay.mods.length === 0 ? (Math.abs((Number(bay.notch?.pos) || 0) - 0.5) < 0.05 ? "EMPTY · CENTRE MODULES SEAT HERE" : "EMPTY") : bay.room < 14 ? "[!] " + bay.room + "PX ROOM · DEEPEN FOR TEXT" : bay.room + "PX ROOM"
            color: bay.mods.length > 0 && bay.room < 14 ? Theme.warningInk : Theme.textSecondary
        }
    }
    Flow {
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: bay.mods
            CustomizerChoice {
                required property string modelData
                width: implicitWidth; implicitWidth: Math.ceil(lbl.advanceWidth) + 22; Layout.fillWidth: false
                text: Catalog.label(modelData) + "  ×"
                hint: "Take " + Catalog.label(modelData) + " out of this bay (back to the right section)"
                onPicked: bay.edit(L => Catalog.removeFromBay(L, bay.ctx.barId, modelData, "right"))
                // TextMetrics has no implicitWidth (NaN chip widths made the Flow re-polish forever); measure at the label's size
                TextMetrics { id: lbl; font.pixelSize: Theme.sizeSm; font.family: Theme.font; text: Catalog.label(modelData) + "  ×" }
            }
        }
        CustomizerChoice {
            width: 54; implicitWidth: 54; Layout.fillWidth: false
            text: bay.picking ? "DONE" : "+ ADD"; active: bay.picking
            hint: "Put a module in this bay"
            onPicked: bay.picking = !bay.picking
        }
    }
    Flow {
        visible: bay.picking
        Layout.fillWidth: true; spacing: 3
        Repeater {
            model: bay.picking ? Catalog.keys().filter(k => bay.mods.indexOf(k) < 0) : []
            CustomizerChoice {
                required property string modelData
                readonly property var at: Catalog.locate(bay.ctx.bar(), modelData, bay.ctx.barId)
                width: implicitWidth; implicitWidth: Math.ceil(pl.advanceWidth) + 14; Layout.fillWidth: false
                text: Catalog.label(modelData)
                hint: at ? "Move from " + (at.section ? at.section.toUpperCase() : "BAY " + (at.bay + 1)) + " into this bay" : "Add to this bay"
                onPicked: bay.edit(L => Catalog.placeInBay(L, bay.ctx.barId, modelData, bay.bayIndex))
                TextMetrics { id: pl; font.pixelSize: Theme.sizeSm; font.family: Theme.font; text: Catalog.label(modelData) }
            }
        }
    }
}
