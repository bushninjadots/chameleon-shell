pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.deck

// CommandDeck — the Aperture Spine (design/command-deck, concept 3). Super+H opens it on KEYS, Super+Shift+T on
// TOOLS, Tab cycles to COMMANDS. A 260px blade docks inside the bezel's left inner line (vernier ruler = group
// index, UPD cartridge on top, CAPTURE cartridge at the foot); the selected row unfolds a 340px inspector leaf.
// Loader-gated: nothing exists, scans or animates while closed. Owns query, selection and placeholder values;
// DeckService owns data and actions.
Scope {
    id: deck

    Loader {
        id: gate
        active: Ui.deckOpen
        sourceComponent: PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "chameleon-deck"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property string query: Ui.deckQuery    // Ui.deckQuery is the one source; DeckSearch writes it
            property string selectedId: ""
            readonly property int sel: Math.max(0, rows.findIndex(row => row.item.id === selectedId))
            property var values: ({})             // placeholder name to typed value, for the selected row
            property string message: ""           // why ENTER did nothing (placeholders left, not installed…)
            property int fillIndex: -1             // active placeholder chip in the inspector, -1 = typing filters
            readonly property var rows: DeckService.rank(query, Ui.deckTab)
            readonly property var anchorsList: DeckService.anchors(rows)
            readonly property var current: rows.length ? rows[Math.min(sel, rows.length - 1)].item : null
            readonly property real topY: Math.max(ShellState.topBarReservedHeight, ShellState.bezelCutTop) + 4
            readonly property real bottomY: Math.max(ShellState.bottomBarReservedHeight, ShellState.bezelCutBottom) + 4
            readonly property real leftX: Math.max(8, ShellState.bezelWidth + ShellState.bezelInnerGap)

            readonly property real usableHeight: Math.max(0, height - topY - bottomY)
            readonly property real usableWidth: Math.max(0, width - 2 * leftX)
            readonly property bool stacked: usableWidth < 520
            readonly property real compactInspectorHeight: Math.min(inspector.contentHeight,
                Math.max(0, Math.min(usableHeight * 0.56, usableHeight - 232)))

            onQueryChanged: { selectedId = ""; message = "" }
            Connections {
                target: Ui
                function onDeckTabChanged() { if (!win.query) win.selectedId = "" }
            }
            onCurrentChanged: { values = ({}); message = ""; fillIndex = -1 }
            Component.onCompleted: { DeckService.scan(); blade.focusSearch() }

            function select(index) {
                if (rows.length) selectedId = rows[Math.max(0, Math.min(rows.length - 1, index))].item.id
            }
            function pinCurrent() {
                if (!current) return
                selectedId = current.id
                DeckService.togglePin(selectedId)
            }
            function move(d) { select(sel + d) }
            function jumpGroup(d) {
                const starts = anchorsList.map(a => a.index)
                if (!starts.length) return
                let i = starts.findIndex(s => s > sel)
                if (d < 0) { const back = starts.filter(s => s < sel); select(back.length ? back[back.length - 1] : 0) }
                else if (i >= 0) select(starts[i])
            }
            function cycleTab(d) {
                const t = DeckService.tabs, i = t.indexOf(Ui.deckTab)
                Ui.deckTab = t[(i + d + t.length) % t.length]
                selectedId = ""
            }
            function runCurrent(background) {
                message = DeckService.run(current, values, background)
                if (!message) Ui.deckOpen = false
            }
            function close() { Ui.deckOpen = false }
            function startFill() { if (current && (current.placeholders || []).length) fillIndex = 0 }
            function endFill() { fillIndex = -1; blade.focusSearch() }

            // scrim: the desktop stays readable behind the spine; click outside closes
            Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35) }
            MouseArea { anchors.fill: parent; Accessible.role: Accessible.Button; Accessible.name: "Close command deck"; Accessible.onPressAction: win.close(); onClicked: win.close() }

            DeckBlade {
                id: blade
                deckWin: win
                x: win.leftX
                y: win.topY
                width: win.stacked ? Math.min(420, win.usableWidth) : Math.min(260, Math.floor(win.usableWidth * 0.43))
                height: win.stacked && win.current ? Math.max(0, win.usableHeight - win.compactInspectorHeight - 8) : win.usableHeight
                transform: Translate { id: bladeSlide; x: Theme.reducedMotion ? 0 : -260 }
                Component.onCompleted: if (!Theme.reducedMotion) slideIn.start()
                NumberAnimation { id: slideIn; target: bladeSlide; property: "x"; to: 0; duration: Theme.animMs(160); easing.type: Easing.OutExpo }
            }

            DeckInspector {
                id: inspector
                deckWin: win
                visible: win.current !== null
                width: win.stacked ? blade.width : Math.min(340, win.usableWidth - blade.width - 8)
                x: win.stacked ? blade.x : blade.x + blade.width + 8
                y: win.stacked ? blade.y + blade.height + 8 : blade.y + 44
                height: win.stacked ? win.compactInspectorHeight : Math.max(0, Math.min(contentHeight, win.height - win.bottomY - y))
            }
        }
    }
}
