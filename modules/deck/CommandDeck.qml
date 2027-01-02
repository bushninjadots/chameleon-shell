pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.deck
import qs.modules.bento

// CommandDeck — the Inkform deck. Super+H opens it on
// KEYS, Super+Shift+T on TOOLS, Tab cycles to COMMANDS and HISTORY. One centred stage: header (ink orb + display prompt + tabs),
// the grouped list on the left, the inspector docked right with UPDATES and CAPTURE under it, a key-hint footer. Living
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
            WlrLayershell.keyboardFocus: leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
            property bool leaving: false          // a command has started and the ink runs into its row: the desktop is yours already
            mask: leaving ? nothing : null
            Region { id: nothing }

            readonly property string query: Ui.deckQuery    // Ui.deckQuery is the one source; DeckHeader writes it
            property string selectedId: ""
            readonly property int sel: Math.max(0, rows.findIndex(row => row.item.id === selectedId))
            property var values: ({})             // placeholder name to typed value, for the selected row
            property string message: ""           // why ENTER did nothing (placeholders left, not installed…)
            property bool keyMap: false            // KEYS as a drawn keyboard (Alt+K); DeckKeyMap.qml, loaded by URL
            property string note: ""               // what just worked: "SUPER + J now runs Files"
            property var assign: null              // a free key picked on the drawn keyboard, waiting for a row: { raw, label }
            property bool assigning: false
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
            readonly property var rows: { const r = DeckService.rank(query, Ui.deckTab); return assign ? r.filter(x => DeckService.giveable(x.item)) : r }
            readonly property var anchorsList: DeckService.anchors(rows)
            SpokenChoice { readonly property var it: win.rows[win.sel]?.item; active: win.visible; text: it ? [it.name].concat(it.keys || []).join(", ") : "" }
            readonly property var current: rows.length ? rows[Math.min(sel, rows.length - 1)].item : null
            readonly property real topY: Math.max(ShellState.topBarReservedHeight, ShellState.bezelCutTop) + 4
            readonly property real bottomY: Math.max(ShellState.bottomBarReservedHeight, ShellState.bezelCutBottom) + 4
            readonly property real leftX: Math.max(8, ShellState.bezelWidth + ShellState.bezelInnerGap)

            onQueryChanged: { selectedId = ""; message = "" }
            Connections {
                target: Ui
                function onDeckTabChanged() { if (!win.query) win.selectedId = "" }
            }
            readonly property string currentId: current ? current.id : ""
            onCurrentIdChanged: { rebinding = false; values = ({}); message = ""; note = ""; fillIndex = -1 }
            Component.onCompleted: { DeckService.scan(); deckHeader.focusInput() }

            function select(index) {
                if (rows.length) selectedId = rows[Math.max(0, Math.min(rows.length - 1, index))].item.id
            }
            function pinCurrent() {
                if (!current || current.source === "run") return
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
                note = ""
                if (assign) { if (current) selectedId = current.id; message = DeckService.giveKeys(current, values, assign); assigning = message === ""; return }
                message = DeckService.run(current, values, background)
                if (message || current.kind === "make") return
                const inks = runInk.can && current.kind !== "key" && current.kind !== "ipc" && !DeckService.seesScreen(current)
                if (inks) { runInk.rowId = current.id; runInk.flow() }
                if (DeckService.keepOpen) return   // a watched background run keeps the deck open
                if (inks) { leaving = true; leave.start() } else Ui.deckOpen = false
            }
            Timer { id: leave; interval: runInk.flowMs; onTriggered: Ui.deckOpen = false }
            Connections {
                target: DeckService
                function onRunCodeChanged() {
                    if (DeckService.runCode === 0 || DeckService.runStopped) runInk.settle()
                    else if (DeckService.runCode > 0) runInk.scatter()
                }
            }
            // a free key from the drawn keyboard: now choose what it does
            function beginAssign(combo) { assign = combo; note = ""; message = ""; selectedId = ""; Ui.deckQuery = ""; Ui.deckTab = "COMMANDS"; deckHeader.focusInput() }
            Connections {
                target: DeckKeys
                function onFinished(ok, error) {
                    if (!win.assigning) return
                    win.assigning = false
                    if (!ok) return              // DeckActions says why
                    win.note = qsTr("%1 now runs “%2”.").arg(win.assign.label.split("+").join(" + ")).arg(win.current ? win.current.name : "")
                    win.assign = null
                }
            }
            function close() { Ui.deckOpen = false }
            function startFill() { if (current && (current.placeholders || []).length) fillIndex = 0 }
            // new keys for the selected shortcut (DeckRebind.qml, over the inspector)
            property bool rebinding: false
            function startRebind() {
                if (!DeckService.giveable(current)) return
                message = current.kind === "key" ? "" : DeckService.callFor(current, values).error || ""      // its fields first
                if (!message) { selectedId = current.id; note = ""; assign = null; rebinding = true }
            }
            function endRebind() { rebinding = false; deckHeader.focusInput() }
            function addToChain() { message = DeckChains.add(current, values) }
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

            PanelShadows { part: "launcher"; z: 0 }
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
                    barId: "top"; fillMode: "solid"; borderMode: "hairline"; borderSize: 1; casts: true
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

                DeckRunInk {
                    id: runInk
                    property string rowId: ""
                    anchors.fill: parent; z: 3
                    visible: deckList.visible && win.visible
                    fromX: deckHeader.x + 30; fromY: deckHeader.y + deckHeader.promptY + deckHeader.promptH / 2 + 18
                    rowX: deckList.x + 30; rowW: deckList.width - 30
                    rowY: { deckList.contentY; deckList.count; const c = deckList.centreOf(rowId || win.currentId); return c < 0 ? -1 : deckList.y + c }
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
                    height: stage.stacked ? Math.max(0, (hints.y - 9 - y) * 0.5 - 4) : Math.max(0, hints.y - 9 - y - 8)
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
                        text: win.query.length > 0 ? qsTr("Nothing found for “%1”").arg(win.query.trim())
                            : Ui.deckTab === "HISTORY" ? qsTr("Nothing run from here yet") : DeckService.scanning ? qsTr("Looking for your tools…") : qsTr("Nothing here yet")
                        elide: Text.ElideMiddle
                        color: Theme.text; font.pixelSize: Theme.sizeMd; font.letterSpacing: 1.2
                    }
                    ChamLabel {
                        visible: win.query.length === 0 && !DeckService.scanning
                        width: parent.width; horizontalAlignment: Text.AlignHCenter
                        text: Ui.deckTab === "HISTORY" ? qsTr("What you start here is listed, to run it again") : qsTr("The deck reads the keys from Hyprland, and your scripts, aliases and tools. None of them has anything for this page.")
                        wrapMode: Text.Wrap
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
                    }
                    ChamLabel {
                        visible: win.query.length > 0
                        width: parent.width; horizontalAlignment: Text.AlignHCenter
                        text: Ui.deckTab === "HISTORY" ? qsTr("Searched what you ran · Esc clears the search") : qsTr("Searched keys, tools and commands · Esc clears the search")
                        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium
                    }
                }

                Column {
                    id: side
                    opacity: Theme.reducedMotion ? 1 : 0
                    x: stage.stacked ? deckList.x : deckList.x + deckList.width + 16
                    y: stage.stacked ? deckList.y + deckList.height + 8 : deckList.y
                    width: stage.stacked ? deckList.width : stage.width - x - stage.pad
                    height: hints.y - 9 - y - 8
                    spacing: 8
                    DeckInspector {
                        id: inspector
                        deckWin: win
                        width: side.width
                        height: Math.max(0, side.height - (chainPane.active ? chainPane.height : caps.height) - side.spacing)
                    }
                    Loader {
                        id: chainPane
                        active: DeckChains.draft !== null
                        visible: active
                        width: side.width; height: Math.max(280, Math.min(360, side.height * 0.6))
                        sourceComponent: DeckChainEdit { deckWin: win; onFocusBack: deckHeader.focusInput() }
                    }
                    Row {
                        id: caps
                        visible: !chainPane.active
                        width: side.width; spacing: 8
                        DeckUpdCap { height: 72; width: Math.floor((caps.width - caps.spacing) * 0.45) }
                        DeckCaptureCap { width: caps.width - caps.spacing - Math.floor((caps.width - caps.spacing) * 0.45) }
                    }
                }

                Rectangle { x: stage.pad; y: hints.y - 10; width: stage.width - 2 * stage.pad; height: 1; color: Theme.hairline }
                DeckHints {
                    id: hints
                    deckWin: win
                    x: stage.pad; y: stage.height - height - 12
                    width: stage.width - 2 * stage.pad
                }
            }
        }
    }
}
