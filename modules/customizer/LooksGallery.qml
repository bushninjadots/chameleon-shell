pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.customizer.pen
import "../../services/state"
import "Looks.js" as Looks

// LooksGallery — HOME's one preset gallery: every preset, grouped Everyday / Themed. It replaces the old
// Presets card (HOME) and the Looks card (STYLE). Picking one previews it through the 10 s auto-revert (ctx.previewPreset).
// Themed looks keep the rich row: their palette and display face, read from presets/<id>.json.
CustomizerCard {
    id: card
    required property var ctx
    property string picked: ""
    readonly property var everyday: Looks.EVERYDAY
    readonly property var themed: Looks.THEMED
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
    // the look in use, and how much you changed since; counted once things settle, only while this page shows
    readonly property string inUse: (ShellState.layout || {}).look || ""
    property int since: 0
    readonly property var watched: [ShellState.layout, ShellState.geometry, card.visible]
    onWatchedChanged: if (card.visible) countTimer.restart()
    PresetLoader { id: presets }
    Timer { id: countTimer; interval: 400; onTriggered: card.since = Math.max(0, presets.changes(card.inUse, ShellState)) }
    function live(v) { return card.inUse === v }
    function nameOf(v) { const l = card.everyday.concat(card.themed).find(o => o.v === v); return l ? l.t.toUpperCase() : v.toUpperCase().replace(/-/g, " ") }

    title: "Looks"
    badge: card.picked.length > 0 && card.ctx.countdown > 0 ? "Preview · " + card.picked.toUpperCase().replace(/-/g, " ") : card.inUse ? card.nameOf(card.inUse) + (card.since ? " · " + (card.since === 1 ? qsTr("1 change since") : qsTr("%1 changes since").arg(card.since)) : qsTr(" · In use")) : (card.everyday.length + card.themed.length) + " looks"
    description: "A look replaces the bar, shape and colours together. Preview one: it reverts in 10 s unless you keep it."

    CustomizerChoice {
        Layout.fillWidth: true
        text: qsTr("Your skins")
        hint: qsTr("Save how your desktop looks now, wallpaper and all, and switch between them")
        onPicked: Ui.skinsOpen = true
    }
    Repeater {
        model: [ { g: "Everyday", list: card.everyday } ]
        ColumnLayout {
            id: grp
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            CustomizerLabel { text: grp.modelData.g; color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
            GridLayout {
                Layout.fillWidth: true
                columns: 3; rowSpacing: 4; columnSpacing: 4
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
    CustomizerLabel { text: "Themed"; color: Theme.textSecondary; font.pixelSize: Theme.sizeText }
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
