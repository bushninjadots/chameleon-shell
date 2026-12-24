pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckActions — the inspector's action row for the selected deck row: Run (primary), Background, Split, Fill in,
// Copy, Pin, Help, and Stop while this row's background run is going. Each button shows its keys.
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
                rows.push({ label: qsTr("Run"), shortcut: qsTr("Enter"), primary: true, name: qsTr("Run this keybind"), fn: () => actions.leaf.deckWin.runCurrent(false) })
            if (!actions.leaf.isKey && item.installed) {
                rows.push({ label: qsTr("Run"), shortcut: qsTr("Enter"), primary: true, fn: () => actions.leaf.deckWin.runCurrent(false) })
                if (item.kind !== "ipc" && !item.tui) {
                    rows.push({ label: qsTr("Background"), name: qsTr("Run in the background and show the result here"), shortcut: qsTr("Shift+Enter"), fn: () => actions.leaf.deckWin.runCurrent(true) })
                    rows.push({ label: qsTr("Split"), name: qsTr("Run beside what is open in the drop-down terminal"), shortcut: qsTr("Alt+Enter"), fn: () => actions.leaf.deckWin.runCurrent("split") })
                }
            }
            if (actions.leaf.phs.length)
                rows.push({ label: qsTr("Fill in"), name: qsTr("Fill in the fields"), shortcut: qsTr("→"), fn: () => { actions.leaf.deckWin.endFill(); actions.leaf.deckWin.startFill() } })
            rows.push({ label: qsTr("Copy"), shortcut: qsTr("Alt+Y"), fn: () => DeckService.copy(item, actions.leaf.deckWin.values) })
            rows.push({ label: DeckService.isPinned(item.id) ? qsTr("Unpin") : qsTr("Pin"), shortcut: qsTr("Alt+P"), fn: () => actions.leaf.deckWin.pinCurrent() })
            if (DeckService.runId === item.id && DeckService.runCode === -1)
                rows.push({ label: qsTr("Stop"), shortcut: "", name: qsTr("Stop the background run"), fn: () => DeckService.stopRun() })
            if (!actions.leaf.isKey && item.kind !== "ipc" && item.installed)
                rows.push({ label: qsTr("Help"), shortcut: qsTr("Alt+/"), fn: () => DeckService.loadHelp(item) })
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
