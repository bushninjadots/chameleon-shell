pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// DeckActions — the inspector's action row for the selected deck row: Run (primary), Background, Split, Fill in,
// Copy, Add to chain, keys (change, give, take away), Pin, Help, and Stop while this row's background run is going. Each button shows its keys.
Flow {
    id: actions
    required property var leaf
    spacing: 4

    Repeater {
        model: {
            const item = actions.leaf.it
            if (!item) return []
            const rows = [], w = actions.leaf.deckWin
            const leave = { label: qsTr("Pin"), shortcut: qsTr("Alt+P"), fn: () => w.pinCurrent() }
            if (DeckService.isPinned(item.id)) leave.label = qsTr("Unpin")
            if (item.kind === "make") return [{ label: qsTr("Start"), shortcut: qsTr("Enter"), primary: true, name: qsTr("Start a new chain"), fn: () => w.runCurrent(false) }]
            if (w.assign) {
                const no = { label: qsTr("Never mind"), shortcut: qsTr("Esc"), fn: () => { w.assign = null } }
                if (!DeckService.giveable(item)) return [no]
                return [{ label: qsTr("Give it %1").arg(w.assign.label.split("+").join(" + ")), shortcut: qsTr("Enter"), primary: true, fn: () => w.runCurrent(false) }]
                    .concat(actions.leaf.phs.length ? [{ label: qsTr("Fill in"), name: qsTr("Fill in the fields"), shortcut: qsTr("→"), fn: () => { w.endFill(); w.startFill() } }] : [], [no])
            }
            if (item.source === "run") return [
                { label: qsTr("Run again"), shortcut: qsTr("Enter"), primary: true, fn: () => w.runCurrent(false) },
                { label: qsTr("Copy"), shortcut: qsTr("Alt+Y"), name: qsTr("Copy the command"), fn: () => DeckService.copy(item, {}) }]
                .concat((item.out || []).length ? [{ label: qsTr("Copy what it said"), shortcut: "", fn: () => DeckService.copyText(item.out.join("\n")) }] : [],
                    [{ label: actions.sure === item.id ? qsTr("Clear it all?") : qsTr("Clear history"), shortcut: "", name: qsTr("Clear the list of what you ran"),
                       fn: () => { if (actions.sure === item.id) DeckRuns.clear(); else actions.sure = item.id } }])
            const own = actions.leaf.isKey ? item.own : actions.leaf.ownKeys ? item.id : ""
            const chain = { label: qsTr("Add to chain"), shortcut: qsTr("Alt+A"), name: qsTr("Add this to a chain of commands"), fn: () => w.addToChain() }
            if (item.source === "app") {
                if (item.runnable) rows.push({ label: qsTr("Press it"), shortcut: qsTr("Enter"), primary: true, name: qsTr("Press this shortcut for me"), fn: () => w.runCurrent(false) })
                rows.push(leave)
                return rows
            }
            if (actions.leaf.isKey && item.runnable)
                rows.push({ label: qsTr("Run"), shortcut: qsTr("Enter"), primary: true, name: qsTr("Run this keybind"), fn: () => w.runCurrent(false) })
            if (actions.leaf.isKey) {
                rows.push({ label: qsTr("Change keys"), shortcut: qsTr("Alt+E"), name: qsTr("Give this shortcut other keys"), fn: () => w.startRebind() })
                if (item.was) rows.push({ label: qsTr("Old keys back"), shortcut: "", name: qsTr("Give it the keys from your Hyprland settings again"), fn: () => DeckKeys.reset(item.desc) })
            }
            if (!actions.leaf.isKey && item.installed) {
                rows.push({ label: qsTr("Run"), shortcut: qsTr("Enter"), primary: true, fn: () => w.runCurrent(false) })
                if (item.kind !== "ipc" && !item.tui) {
                    rows.push({ label: qsTr("Background"), name: qsTr("Run in the background and show the result here"), shortcut: qsTr("Shift+Enter"), fn: () => w.runCurrent(true) })
                    rows.push({ label: qsTr("Split"), name: qsTr("Run beside what is open in the drop-down terminal"), shortcut: qsTr("Alt+Enter"), fn: () => w.runCurrent("split") })
                }
            }
            if (actions.leaf.phs.length)
                rows.push({ label: qsTr("Fill in"), name: qsTr("Fill in the fields"), shortcut: qsTr("→"), fn: () => { w.endFill(); w.startFill() } })
            if (item.chain) {
                rows.push({ label: qsTr("Change"), shortcut: "", name: qsTr("Change this chain"), fn: () => DeckChains.edit(item.chain) })
                rows.push({ label: actions.sure === item.id ? qsTr("Delete it?") : qsTr("Delete"), shortcut: "", name: qsTr("Delete this chain"),
                    fn: () => { if (actions.sure === item.id) DeckChains.remove(item.chain); else actions.sure = item.id } })
            }
            if (!actions.leaf.isKey && DeckService.giveable(item))
                rows.push({ label: own ? qsTr("Change keys") : qsTr("Give it keys"), shortcut: qsTr("Alt+E"), name: qsTr("Choose keys that run this"), fn: () => w.startRebind() })
            if (own) rows.push({ label: qsTr("Take keys away"), shortcut: "", name: qsTr("These keys do nothing any more"), fn: () => DeckKeys.take(own) })
            if (!item.chain) {
                rows.push({ label: qsTr("Copy"), shortcut: qsTr("Alt+Y"), fn: () => DeckService.copy(item, w.values) })
                if (item.installed !== false && (!actions.leaf.isKey || item.runnable)) rows.push(chain)
            }
            rows.push(leave)
            if (DeckService.runId === item.id && DeckService.runCode === -1)
                rows.push({ label: qsTr("Stop"), shortcut: "", name: qsTr("Stop the background run"), fn: () => DeckService.stopRun() })
            if (!actions.leaf.isKey && item.kind !== "ipc" && !item.chain && item.installed)
                rows.push({ label: qsTr("Help"), shortcut: qsTr("Alt+/"), fn: () => DeckService.loadHelp(item) })
            return rows
        }
        delegate: DeckButton {
            id: chip
            required property var modelData
            maxWidth: actions.width
            text: chip.modelData.shortcut ? chip.modelData.label + "  " + chip.modelData.shortcut : chip.modelData.label
            label: chip.modelData.name || chip.modelData.label
            primary: chip.modelData.primary === true
            onActivated: {
                const invoke = chip.modelData.fn
                actions.leaf.deckWin.endFill()
                invoke()
            }
            onEscaped: actions.leaf.deckWin.endFill()
        }
    }
    property string sure: ""      // the row whose Delete or Clear was pressed once
    Connections { target: actions.leaf; function onItIdChanged() { actions.sure = "" } }
    Connections {
        target: DeckKeys
        function onFinished(ok, error) {
            if (actions.leaf.deckWin.rebinding) return
            DeckService.scan()
            if (!ok) actions.leaf.deckWin.message = DeckKeys.why(error)
        }
    }
}
