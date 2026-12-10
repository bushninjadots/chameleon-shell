pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.customizer.pen

// LooksGallery — HOME's one preset gallery: all 7 presets, grouped Everyday / Themed. It replaces the old
// Presets card (HOME) and the Looks card (STYLE). Picking one previews it through the 10 s auto-revert (ctx.previewPreset).
// Themed looks keep the rich row: their palette and display face, read from presets/<id>.json.
CustomizerCard {
    id: card
    required property var ctx
    property string picked: ""
    readonly property var everyday: [
        { v: "minimal-islands", t: "MINIMAL", h: "Floating islands, low density" },
        { v: "classic-island", t: "CLASSIC ISLAND", h: "One glass notch island, rounded" },
        { v: "rounded-islands", t: "ROUNDED", h: "Solid rounded islands" },
        { v: "glass-pills", t: "GLASS PILLS", h: "Pill islands with glass fill" },
        { v: "whisper-minimal", t: "WHISPER", h: "Frameless, centred, barely there" } ]
    readonly property var themed: [
        { v: "faultline", t: "Faultline", d: "Split corner controls, full-height event rail, windows pressed into a dot-field fault line" },
        { v: "neon-noir", t: "Neon Noir", d: "Letter-flip window title, glitch clock, slanted workspace tabs, neon colours, glow borders" } ]
    // measured idle cost per look (tools/perf-baseline.py writes presets/cost/looks.json); data, not a fault: no amber
    property var cost: ({})
    FileView {
        path: Quickshell.shellDir + "/presets/cost/looks.json"
        watchChanges: true; printErrors: false
        onFileChanged: reload()
        onLoaded: { try { card.cost = JSON.parse(text()) } catch (e) { card.cost = ({}) } }
        onLoadFailed: card.cost = ({})
    }
    function costText(v) {
        const c = card.cost[v]
        if (c && c.notIdle && c.notIdle.length) return ""   // measured while music or indexing ran: not a fair number
        return c ? c.cpuPct.toFixed(1) + "% CPU · " + c.wakeups + "/s · " + c.rssMb + " MB · " + String(c.tier).toUpperCase() : ""
    }
    function preview(v, label) { card.picked = v; card.ctx.previewPreset(v, label) }
    function live(v) { return card.picked === v && card.ctx.countdown > 0 }

    title: "Looks"
    badge: card.picked.length > 0 && card.ctx.countdown > 0 ? "PREVIEW · " + card.picked.toUpperCase().replace(/-/g, " ") : "7 LOOKS"
    description: "A look replaces the bar, shape and colours together. Preview one: it reverts in 10 s unless you keep it."

    Repeater {
        model: [ { g: "EVERYDAY", list: card.everyday } ]
        ColumnLayout {
            id: grp
            required property var modelData
            Layout.fillWidth: true
            spacing: Theme.spaceXs
            CustomizerLabel { text: grp.modelData.g; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            GridLayout {
                Layout.fillWidth: true
                columns: 3; rowSpacing: Theme.spaceXs; columnSpacing: Theme.spaceXs
                Repeater {
                    model: grp.modelData.list
                    CustomizerChoice {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.t
                        hint: modelData.h + (card.costText(modelData.v) ? "\n" + card.costText(modelData.v) : "")
                        active: card.live(modelData.v)
                        onPicked: card.preview(modelData.v, modelData.t)
                    }
                }
            }
        }
    }
    CustomizerLabel { text: "THEMED"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    // hover a look for its measured cost; this line says when it was measured
    CustomizerLabel {
        visible: !!card.cost._meta
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        color: Theme.muted; font.pixelSize: Theme.sizeRead
        text: card.cost._meta ? qsTr("Idle cost measured %1 (hover a look). tools/perf-baseline.py refreshes it.").arg(String(card.cost._meta.generatedAt).slice(0, 10)) : ""
    }
    Repeater {
        model: card.themed
        PenLookRow {
            required property var modelData
            Layout.fillWidth: true
            presetId: modelData.v
            name: modelData.t
            desc: modelData.d + (card.costText(modelData.v) ? " · " + card.costText(modelData.v) : "")
            active: card.live(modelData.v)
            onActivated: card.preview(modelData.v, modelData.t.toUpperCase())
        }
    }
}
