pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.deck
import qs.modules.bento

// CommandDeck — the Inkform deck (docs/superpowers/specs/2026-12-10-inkform-deck-design.md). Super+H opens it on
// KEYS, Super+Shift+T on TOOLS, Tab cycles to COMMANDS. One centred stage: header (ink orb + display prompt + tabs),
// the grouped list on the left, the inspector docked right with UPD and CAPTURE under it, a key-hint footer. Living
// ink (DeckInk) sits between the glass and the content. Loader-gated: nothing exists, scans or animates while closed.
// Owns query, selection and placeholder values; DeckService owns data and actions.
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

            readonly property string query: Ui.deckQuery    // Ui.deckQuery is the one source; DeckHeader writes it
            property string selectedId: ""
            readonly property int sel: Math.max(0, rows.findIndex(row => row.item.id === selectedId))
            property var values: ({})             // placeholder name to typed value, for the selected row
            property string message: ""           // why ENTER did nothing (placeholders left, not installed…)
            property bool keyMap: false            // KEYS as a drawn keyboard (Alt+K); DeckKeyMap.qml, loaded by URL
            property int fillIndex: -1
            property int suggestIndex: -1          // highlighted suggestion for the active field, -1 = none
            property Item fillInput: null          // the active field's TextInput (DeckInspector sets it)
            onFillIndexChanged: { suggestIndex = -1; if (fillIndex < 0) DeckService.clearSuggestions() }
            function acceptSuggestion(s) {
                const ph = (current && current.placeholders || [])[fillIndex]
                if (!ph) return
                const v = Object.assign({}, values); v[ph] = s; values = v
                if (fillInput) { fillInput.text = s; fillInput.cursorPosition = s.length }
                suggestIndex = -1
                DeckService.suggest(ph, s)      // a folder: offer what is inside it next
            }             // active placeholder chip in the inspector, -1 = typing filters
            readonly property var rows: DeckService.rank(query, Ui.deckTab)
            readonly property var anchorsList: DeckService.anchors(rows)
            readonly property var current: rows.length ? rows[Math.min(sel, rows.length - 1)].item : null
            readonly property real topY: Math.max(ShellState.topBarReservedHeight, ShellState.bezelCutTop) + 4
            readonly property real bottomY: Math.max(ShellState.bottomBarReservedHeight, ShellState.bezelCutBottom) + 4
            readonly property real leftX: Math.max(8, ShellState.bezelWidth + ShellState.bezelInnerGap)

            onQueryChanged: { selectedId = ""; message = "" }
            Connections {
                target: Ui
                function onDeckTabChanged() { if (!win.query) win.selectedId = "" }
            }
            onCurrentChanged: { values = ({}); message = ""; fillIndex = -1 }
            Component.onCompleted: { DeckService.scan(); deckHeader.focusInput() }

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
            // background: true = Shift+Enter (watched background run), "split" = Alt+Enter (a split pane in the dropdown)
            function runCurrent(background) {
                message = DeckService.run(current, values, background)
                if (!message && !DeckService.keepOpen) Ui.deckOpen = false   // a watched background run keeps the deck open
            }
            function close() { Ui.deckOpen = false }
            function startFill() { if (current && (current.placeholders || []).length) fillIndex = 0 }
            function endFill() { fillIndex = -1; deckHeader.focusInput() }

            readonly property real usableHeight: Math.max(0, height - topY - bottomY)
            readonly property real usableWidth: Math.max(0, width - 2 * leftX)

            // scrim: the desktop stays faintly visible; click outside closes
            Rectangle {
                id: scrim
                anchors.fill: parent; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.55)
                opacity: Theme.reducedMotion ? 1 : 0
                OpacityAnimator on opacity { running: !Theme.reducedMotion; from: 0; to: 1; duration: Theme.animMs(180) }
            }
            MouseArea { anchors.fill: parent; Accessible.role: Accessible.Button; Accessible.name: qsTr("Close command deck"); Accessible.onPressAction: win.close(); onClicked: win.close() }

            Item {
                id: stage
                width: Math.min(1180, win.usableWidth - 32)
                height: Math.min(720, win.usableHeight - 32)
                x: win.leftX + Math.round((win.usableWidth - width) / 2)
                y: win.topY + Math.round((win.usableHeight - height) / 2)
                readonly property bool stacked: width < 900
                readonly property real pad: 18

                // open: the stage scales 0.97 → 1 and fades; the list and the side column follow 40ms apart
                opacity: Theme.reducedMotion ? 1 : 0
                scale: Theme.reducedMotion ? 1 : 0.97
                Component.onCompleted: if (!Theme.reducedMotion) arrive.start()
                ParallelAnimation {
                    id: arrive
                    OpacityAnimator { target: stage; from: 0; to: 1; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
                    ScaleAnimator { target: stage; from: 0.97; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutExpo }
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.animMs(40) }
                        OpacityAnimator { target: deckList; from: 0; to: 1; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.animMs(80) }
                        OpacityAnimator { target: side; from: 0; to: 1; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
                    }
                }

                MouseArea { anchors.fill: parent }       // clicks on the stage never reach the scrim
                AdaptiveContainer {                      // glass body: the blurred desktop shows through; glassFloor keeps text readable
                    anchors.fill: parent
                    barId: "top"; fillMode: "solid"; borderMode: "hairline"; borderSize: 1
                    radius: Theme.corner(12); chamfer: Math.min(inh("chamferSize", 0), 8)
                    fillColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.78, Theme.glassFloor))   // Hyprland blurs behind it (layer rule blur-deck)
                    strokeColor: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.28)
                }

                BentoInkBackdrop {   // global layout.inkBackdrop silk behind the deck ink, driven by deckPtrInk
                    anchors.fill: parent
                    anchors.margins: 1
                    clip: true
                    shown: win.visible
                    showAmbientOrb: false
                    cornerRadius: Theme.corner(12)
                    silkOpacity: 0.24
                    useExternalPointer: true
                    extMousePos: deckPtrInk.pointerPos
                    extMouseStrength: deckPtrInk.pointerStrength
                }
                PointerInkLayer { id: deckPtrInk; anchors.fill: parent; z: 55; active: win.visible }   // pointer ink wake (layout.pointerInk)

                DeckInk {
                    id: ink
                    anchors.fill: parent
                    deckWin: win
                    header: deckHeader
                    list: deckList
                }

                DeckHeader {
                    id: deckHeader
                    deckWin: win
                    x: stage.pad; y: 12
                    width: stage.width - 2 * stage.pad
                }

                DeckList {
                    id: deckList
                    visible: keyMapLoader.status !== Loader.Ready
                    opacity: Theme.reducedMotion ? 1 : 0
                    deckWin: win
                    x: stage.pad; y: deckHeader.y + deckHeader.height + 8
                    width: stage.stacked ? stage.width - 2 * stage.pad : Math.floor((stage.width - 2 * stage.pad) * 0.56)
                    height: stage.stacked ? Math.max(0, (hints.y - y) * 0.5 - 4) : Math.max(0, hints.y - y - 8)
                }
                // KEYS keyboard map (Alt+K): DeckKeyMap.qml covers the list area. Loaded by URL with its deckWin, so a
                // missing or broken file leaves the list in place instead of breaking the deck.
                Loader {
                    id: keyMapLoader
                    x: deckList.x; y: deckList.y; width: deckList.width; height: deckList.height
                    readonly property bool want: win.keyMap && Ui.deckTab === "KEYS" && win.query === ""
                    onWantChanged: want ? setSource(Qt.resolvedUrl("DeckKeyMap.qml"), { deckWin: win }) : setSource("")
                    z: 2
                }
                Column {
                    visible: win.rows.length === 0
                    x: deckList.x + 30; width: deckList.width - 30
                    anchors.verticalCenter: deckList.verticalCenter
                    spacing: 8
                    ChamLabel {
                        width: parent.width; horizontalAlignment: Text.AlignHCenter
                        text: win.query.length > 0 ? qsTr("NOTHING FOR “%1”").arg(win.query.trim())
                            : DeckService.scanning ? qsTr("SCANNING THE DECK…") : qsTr("NOTHING HERE YET")
                        elide: Text.ElideMiddle
                        color: Theme.text; font.pixelSize: Theme.sizeMd; font.letterSpacing: 1.2
                    }
                    ChamLabel {
                        visible: win.query.length > 0
                        width: parent.width; horizontalAlignment: Text.AlignHCenter
                        text: qsTr("Searched keys, tools and commands · Esc clears the filter")
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                    }
                }

                Column {
                    id: side
                    opacity: Theme.reducedMotion ? 1 : 0
                    x: stage.stacked ? deckList.x : deckList.x + deckList.width + 16
                    y: stage.stacked ? deckList.y + deckList.height + 8 : deckList.y
                    width: stage.stacked ? deckList.width : stage.width - x - stage.pad
                    height: hints.y - y - 8
                    spacing: 8
                    DeckInspector {
                        id: inspector
                        deckWin: win
                        width: side.width
                        height: Math.max(0, side.height - caps.height - side.spacing)
                    }
                    Row {
                        id: caps
                        width: side.width; spacing: 8
                        DeckUpdCap { height: 72; width: Math.floor((caps.width - caps.spacing) * 0.45) }
                        DeckCaptureCap { width: caps.width - caps.spacing - Math.floor((caps.width - caps.spacing) * 0.45) }
                    }
                }

                Rectangle { x: stage.pad; y: hints.y - 1; width: stage.width - 2 * stage.pad; height: 1; color: Theme.hairline }
                ChamLabel {
                    id: hints
                    x: stage.pad; y: stage.height - height - 10
                    width: stage.width - 2 * stage.pad
                    elide: Text.ElideRight
                    topPadding: 8
                    // only what works on the selected row
                    text: {
                        const it = win.current
                        const nav = win.query ? qsTr("↑↓ move · PgUp/PgDn groups · Alt+1..3 tabs") : qsTr("↑↓ move · PgUp/PgDn groups · Tab or Alt+1..3 tabs")
                        if (!it) return nav + qsTr(" · Esc close")
                        if (it.kind === "key") return nav + (it.runnable ? qsTr(" · Enter run") : "") + qsTr(" · Alt+K keyboard map · Alt+Y copy combo · Alt+P pin · Esc close")
                        const fill = (it.placeholders || []).length ? qsTr(" · → fill fields") : ""
                        const bg = it.kind !== "ipc" && !it.tui ? qsTr(" · Shift+Enter background · Alt+Enter split") : ""
                        return nav + qsTr(" · Enter run") + bg + fill + qsTr(" · Alt+Y copy · Alt+P pin · ? help · Esc close")
                    }
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                }
            }
        }
    }
}
