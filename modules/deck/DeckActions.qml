pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckActions — the inspector's action row for the selected deck row: Run (primary), BG, Fill, Copy, Pin, Help, and
// Stop while this row's background run is going. Short labels with key glyphs; full names for screen readers.
Flow {
    id: actions
    required property var leaf
    spacing: 4

    Repeater {
        model: {
            const item = actions.leaf.it
            if (!item) return []
            const rows = []
            if (actions.leaf.isKey && item.runnable)
                rows.push({ label: qsTr("Run"), shortcut: qsTr("⏎"), primary: true, name: qsTr("Run this keybind"), fn: () => actions.leaf.deckWin.runCurrent(false) })
            if (!actions.leaf.isKey && item.installed) {
                rows.push({ label: qsTr("Run"), shortcut: qsTr("⏎"), primary: true, fn: () => actions.leaf.deckWin.runCurrent(false) })
                if (item.kind !== "ipc" && !item.tui)
                    rows.push({ label: qsTr("BG"), name: qsTr("Run in background"), shortcut: qsTr("⇧⏎"), fn: () => actions.leaf.deckWin.runCurrent(true) })
                    rows.push({ label: qsTr("SPLIT"), name: qsTr("Run in a split pane of the dropdown"), shortcut: qsTr("Alt+⏎"), fn: () => actions.leaf.deckWin.runCurrent("split") })
            }
            if (actions.leaf.phs.length)
                rows.push({ label: qsTr("Fill"), name: qsTr("Fill fields"), shortcut: qsTr("→"), fn: () => { actions.leaf.deckWin.endFill(); actions.leaf.deckWin.startFill() } })
            rows.push({ label: qsTr("Copy"), shortcut: qsTr("⌥Y"), fn: () => DeckService.copy(item, actions.leaf.deckWin.values) })
            rows.push({ label: DeckService.isPinned(item.id) ? qsTr("Unpin") : qsTr("Pin"), shortcut: qsTr("⌥P"), fn: () => actions.leaf.deckWin.pinCurrent() })
            if (DeckService.runId === item.id && DeckService.runCode === -1)
                rows.push({ label: qsTr("Stop"), shortcut: "", name: qsTr("Stop the background run"), fn: () => DeckService.stopRun() })
        if (!actions.leaf.isKey && item.kind !== "ipc")
                rows.push({ label: qsTr("Help"), shortcut: qsTr("⌥/"), fn: () => DeckService.loadHelp(item) })
            return rows
        }
        delegate: Rectangle {
            id: chip
            required property var modelData
            width: Math.min(actions.width, caption.implicitWidth + 18)
            height: 28
            readonly property bool primary: chip.modelData.primary === true
            radius: Theme.corner(5)
            color: chip.primary ? Theme.signal : action.containsMouse ? Theme.elevated : Theme.surface
            border.width: 1
            border.color: chip.primary || action.activeFocus ? Theme.signal : Theme.hairline

            Mono {
                id: caption
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 12)
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: chip.modelData.shortcut ? chip.modelData.label + "  " + chip.modelData.shortcut : chip.modelData.label
                font.pixelSize: Theme.sizeXs
                color: chip.primary ? Theme.base : Theme.text
            }
            PanelAction {
                id: action
                anchors.fill: parent
                label: chip.modelData.name || chip.modelData.label
                hoverEnabled: true
                onActivated: {
                    const invoke = chip.modelData.fn
                    actions.leaf.deckWin.endFill()
                    invoke()
                }
                Keys.onEscapePressed: actions.leaf.deckWin.endFill()
            }
        }
    }
    component Mono: ChamLabel { font.letterSpacing: 0.4 }
}
