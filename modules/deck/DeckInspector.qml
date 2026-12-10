pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components

// DeckInspector — the docked right panel of the Inkform deck for the selected row: group, name, blurb,
// the command with <placeholder> chips (TAB / RIGHT steps into them, typing fills the active one, ENTER runs),
// the token anatomy, help (? loads cached tldr / --help) and one hint line built from what this row can do.
Item {
    id: leaf
    required property var deckWin
    readonly property var it: deckWin.current
    readonly property bool isKey: it !== null && it.kind === "key"
    readonly property var parts: it && !isKey ? String(it.run).split(/(<[a-z0-9_-]+>)/).filter(p => p.length) : []
    readonly property var phs: it ? (it.placeholders || []) : []
    readonly property var family: {
        if (!isKey) return []
        const mods = k => String(k || "").split("+").slice(0, -1).join("+")
        const mine = mods(it.keys[0])
        return DeckService.items.filter(x => x.group === it.group && x.id !== it.id)
            .sort((a, b) => (mods(b.keys[0]) === mine) - (mods(a.keys[0]) === mine))
    }
    readonly property var siblings: family.slice(0, 8)
    // each new selection fades its text in (the panel itself never moves)
    // a new selection crossfades in with a 6px slide once it has held 60ms, so fast scrolling never thrashes
    onItChanged: { scroller.contentY = 0; autoHelp.restart(); if (!Theme.reducedMotion) settle.restart() }
    Timer { id: settle; interval: 60; onTriggered: unfold.restart() }
    // a tool row held for 350ms loads its help (cached tldr, else --help) into the empty space below the anatomy
    Timer {
        id: autoHelp
        interval: 350
        onTriggered: if (leaf.it && !leaf.isKey && leaf.it.kind !== "ipc" && leaf.it.installed) DeckService.loadHelp(leaf.it)
    }
    ParallelAnimation {
        id: unfold
        OpacityAnimator { target: scroller; from: 0.3; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
        NumberAnimation { target: leafSlide; property: "y"; from: 6; to: 0; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
    }

    component Mono: ChamLabel { font.letterSpacing: 0.4 }

    MouseArea { anchors.fill: parent }
    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: Theme.hairline }

    Column {   // nothing selected: what the deck does
        visible: leaf.it === null
        x: 18; y: 18; width: Math.max(0, parent.width - 36)
        spacing: Theme.spaceMd
        Mono { text: qsTr("COMMAND DECK"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.2 }
        Mono {
            width: parent.width; wrapMode: Text.WordWrap; font.weight: Font.Medium; color: Theme.textSecondary
            text: qsTr("KEYS lists every keybind. TOOLS and COMMANDS run in a terminal (Enter) or in the background (Shift+Enter). Type to search all three at once; Alt+P pins a row to the top of its tab.")
        }
    }

    Flickable {
        id: scroller
        transform: Translate { id: leafSlide }
        visible: leaf.it !== null
        x: 18; y: 16; width: Math.max(0, parent.width - 36)
        height: Math.max(0, actions.y - y - 10)
        contentWidth: width
        contentHeight: col.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Controls.ScrollBar.vertical: ChameleonScrollBar {}
        Column {
            id: col
            width: scroller.width
            spacing: Theme.spaceMd

            Mono { text: leaf.it ? leaf.it.group : ""; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Mono { width: parent.width; wrapMode: Text.Wrap; text: leaf.it ? leaf.it.name : ""; font.pixelSize: String(text).length > 28 ? Theme.sizeLg : Theme.sizeXl }
            Mono {
                width: parent.width; wrapMode: Text.WordWrap
                visible: text.length > 0
                text: !leaf.it ? "" : leaf.isKey ? "" : leaf.it.installed ? leaf.it.blurb : "[!] " + qsTr("not installed") + (leaf.it.blurb ? " · " + leaf.it.blurb : "")
                color: leaf.it && !leaf.it.installed ? Theme.warningInk : Theme.textSecondary
                font.weight: Font.Medium
            }

            Mono {
                visible: leaf.it !== null && !leaf.isKey
                width: parent.width; wrapMode: Text.WordWrap
                color: Theme.textSecondary
                text: !leaf.it ? "" : !leaf.it.installed ? qsTr("Unavailable")
                    : leaf.it.kind === "ipc" ? qsTr("Runs in Chameleon")
                    : leaf.it.tui ? qsTr("Opens a terminal interface")
                    : qsTr("Runs in a terminal · Shift+Enter runs in background")
            }
            Mono {
                visible: leaf.phs.some(key => !(leaf.deckWin.values[key] || "").trim())
                width: parent.width; wrapMode: Text.WordWrap
                color: Theme.textSecondary
                text: qsTr("Required: %1").arg(leaf.phs.filter(key => !(leaf.deckWin.values[key] || "").trim()).join(", "))
            }

            // key combos as caps
            Flow {
                visible: leaf.isKey
                width: parent.width; spacing: Theme.spaceSm
                Repeater {
                    model: leaf.isKey ? leaf.it.keys : []
                    Row {                // one combo: separate caps, the same style as the list rows
                        id: combo
                        required property string modelData
                        spacing: 5
                        Repeater {
                            model: combo.modelData.split("+").map(k => k.trim()).filter(k => k)
                            Rectangle {
                                id: cap
                                required property string modelData
                                width: Math.max(30, capT.implicitWidth + 14); height: 30; radius: 5
                                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                                Mono { id: capT; anchors.centerIn: parent; text: cap.modelData; font.pixelSize: Theme.sizeMd }
                            }
                        }
                    }
                }
            }

            // keys: the other binds of the same group, so the panel teaches the family; click one to select it
            Column {
                visible: leaf.isKey && leaf.siblings.length > 0
                width: parent.width; spacing: Theme.spaceXxs; topPadding: 14
                Mono {
                    text: qsTr("ALSO IN %1").arg(leaf.it ? String(leaf.it.group).replace(/^KEYS \/\/ /, "") : "")
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.2
                    bottomPadding: Theme.spaceXs
                }
                Repeater {
                    model: leaf.siblings
                    Item {
                        id: sib
                        required property var modelData
                        width: parent.width; height: 26
                        Rectangle { anchors.fill: parent; radius: 5; visible: sibHover.hovered; color: Theme.elevated }
                        Mono {
                            x: 6; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - sibKeys.implicitWidth - 24; elide: Text.ElideRight
                            text: sib.modelData.name; color: Theme.textSecondary; font.weight: Font.Medium
                        }
                        Mono {
                            id: sibKeys
                            anchors.right: parent.right; anchors.rightMargin: Theme.spaceSm; anchors.verticalCenter: parent.verticalCenter
                            text: String(sib.modelData.keys[0] || "").split("+").join(" + ")
                            color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
                        }
                        HoverHandler { id: sibHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                const i = leaf.deckWin.rows.findIndex(r => r.item.id === sib.modelData.id)
                                if (i >= 0) leaf.deckWin.select(i)
                            }
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Select %1").arg(sib.modelData.name)
                    }
                }
                Mono {
                    visible: leaf.family.length > leaf.siblings.length
                    text: qsTr("+%1 more in the list").arg(leaf.family.length - leaf.siblings.length)
                    color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium
                    leftPadding: Theme.spaceSm; topPadding: Theme.spaceXs
                }
            }

            // the command; placeholders are chips, the active one takes typing
            Flow {
                visible: !leaf.isKey
                width: parent.width; spacing: 0
                Mono { text: "$ "; color: Theme.signalInk; font.pixelSize: Theme.sizeMd }
                Repeater {
                    model: leaf.parts
                    Item {
                        id: part
                        required property string modelData
                        readonly property string ph: /^<.*>$/.test(modelData) ? modelData.slice(1, -1) : ""
                        readonly property int phIndex: ph ? leaf.phs.indexOf(ph) : -1
                        readonly property bool active: ph !== "" && leaf.deckWin.fillIndex === phIndex
                        // a zero-width space after each "/" lets long paths break at a folder, not mid-name
                        readonly property string shown: ph ? (leaf.deckWin.values[ph] || modelData) : modelData.replace(/\//g, "/\u200b")
                        width: Math.min(col.width, Math.max(partT.implicitWidth + (ph ? 6 : 0), part.active ? 48 : 0))
                        height: Math.max(20, partT.implicitHeight + 4)
                        Rectangle {
                            visible: part.ph !== ""
                            anchors.fill: parent
                            color: Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, part.active ? 0.18 : 0.08)
                            border.width: 1; border.color: part.active ? Theme.nominal : Theme.hairline
                        }
                        Mono {
                            id: partT
                            x: part.ph ? 3 : 0; anchors.verticalCenter: parent.verticalCenter
                            text: part.shown; font.pixelSize: Theme.sizeMd
                            width: Math.max(0, parent.width - x * 2); wrapMode: Text.Wrap
                            color: part.ph ? Theme.nominalInk : Theme.text
                            visible: !part.active
                        }
                        TapHandler {
                            enabled: part.phIndex >= 0 && !part.active
                            onTapped: leaf.deckWin.fillIndex = part.phIndex
                        }
                        TextInput {
                            visible: part.active
                            x: 3; width: Math.max(0, parent.width - 6); clip: true; anchors.verticalCenter: parent.verticalCenter
                            focus: part.active
                            onVisibleChanged: if (visible) {
                                forceActiveFocus()
                                Qt.callLater(function() {
                                    if (!part.active) return
                                    const y = part.mapToItem(col, 0, 0).y
                                    if (y < scroller.contentY || y + part.height > scroller.contentY + scroller.height)
                                        scroller.contentY = Math.max(0, Math.min(y, scroller.contentHeight - scroller.height))
                                })
                            }
                            text: leaf.deckWin.values[part.ph] || ""
                            color: Theme.nominalInk; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                            onTextEdited: { const v = Object.assign({}, leaf.deckWin.values); v[part.ph] = text; leaf.deckWin.values = v }
                            Accessible.role: Accessible.EditableText
                            Accessible.name: qsTr("Value for %1").arg(part.ph)
                            Keys.onPressed: e => {
                                const w = leaf.deckWin
                                if (e.key === Qt.Key_Tab) w.fillIndex = (w.fillIndex + 1) % leaf.phs.length
                                else if (e.key === Qt.Key_Backtab) w.fillIndex = (w.fillIndex - 1 + leaf.phs.length) % leaf.phs.length
                                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.runCurrent(e.modifiers & Qt.ShiftModifier)
                                else if (e.key === Qt.Key_Escape) w.endFill()
                                else return
                                e.accepted = true
                            }
                        }
                    }
                }
            }
            Mono { visible: leaf.deckWin.message.length > 0; width: parent.width; wrapMode: Text.WordWrap
                   text: "[!] " + leaf.deckWin.message; color: Theme.warningInk; font.pixelSize: Theme.sizeXs }

            // anatomy: one row per token, signal tick + explanation
            Column {
                visible: !leaf.isKey && leaf.it && (leaf.it.anatomy || []).length > 0
                width: parent.width; spacing: Theme.spaceSm; topPadding: Theme.spaceXs
                Repeater {
                    model: leaf.it && !leaf.isKey ? (leaf.it.anatomy || []) : []
                    Item {
                        id: tok
                        required property var modelData
                        width: parent.width
                        height: tokenText.implicitHeight + detail.implicitHeight + 4
                        Rectangle { x: 4; width: 1; height: 14; color: Theme.signal }
                        Mono { id: tokenText; x: 14; width: parent.width - x; wrapMode: Text.WrapAnywhere; text: tok.modelData[0] }
                        Mono {
                            id: detail
                            x: 14; y: tokenText.height + 2; width: parent.width - x
                            text: tok.modelData[1]
                            wrapMode: Text.WordWrap
                            color: Theme.textSecondary; font.weight: Font.Medium; font.pixelSize: Theme.sizeXs
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.hairline; visible: helpT.visible || helpHint.visible }
            Mono { id: helpHint; visible: !leaf.isKey && DeckService.helpFor !== (leaf.it ? leaf.it.id : "") && leaf.it && leaf.it.kind !== "ipc"
                   text: qsTr("? for help"); color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Text {
                id: helpT
                visible: leaf.it !== null && DeckService.helpFor === leaf.it.id
                width: parent.width
                maximumLineCount: 40
                elide: Text.ElideRight
                text: DeckService.helpLoading ? qsTr("loading help…") : DeckService.helpText
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
        }
    }

    Rectangle {   // the help scrolls: fade its cut edge so it never looks clipped by accident
        visible: leaf.it !== null && scroller.contentHeight > scroller.height + scroller.contentY + 2
        x: scroller.x; y: scroller.y + scroller.height - height; width: scroller.width; height: 28
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0) }
            GradientStop { position: 1.0; color: Theme.surface }
        }
    }
    Rectangle { visible: leaf.it !== null; x: 18; y: actions.y - 6; width: actions.width; height: 1; color: Theme.hairline }
    Flow {
        id: actions
        x: 18; y: parent.height - height - 10; width: Math.max(0, parent.width - 36)
        spacing: Theme.spaceXs

        Repeater {
            model: {
                const item = leaf.it
                if (!item) return []
                const rows = []
                if (!leaf.isKey && item.installed) {
                    rows.push({ label: qsTr("Run"), shortcut: qsTr("⏎"), primary: true, fn: () => leaf.deckWin.runCurrent(false) })
                    if (item.kind !== "ipc" && !item.tui)
                        rows.push({ label: qsTr("BG"), name: qsTr("Run in background"), shortcut: qsTr("⇧⏎"), fn: () => leaf.deckWin.runCurrent(true) })
                }
                if (leaf.phs.length)
                    rows.push({ label: qsTr("Fill"), name: qsTr("Fill fields"), shortcut: qsTr("→"), fn: () => { leaf.deckWin.endFill(); leaf.deckWin.startFill() } })
                rows.push({ label: qsTr("Copy"), shortcut: qsTr("⌥Y"), fn: () => DeckService.copy(item, leaf.deckWin.values) })
                rows.push({ label: DeckService.isPinned(item.id) ? qsTr("Unpin") : qsTr("Pin"), shortcut: qsTr("⌥P"), fn: () => leaf.deckWin.pinCurrent() })
                if (!leaf.isKey && item.kind !== "ipc")
                    rows.push({ label: qsTr("Help"), shortcut: qsTr("⌥/"), fn: () => DeckService.loadHelp(item) })
                return rows
            }
            delegate: Rectangle {
                id: chip
                required property var modelData
                width: Math.min(actions.width, caption.implicitWidth + 18)
                height: 28
                readonly property bool primary: chip.modelData.primary === true
                radius: 5
                color: chip.primary ? Theme.signal : action.containsMouse ? Theme.elevated : Theme.surface
                border.width: 1
                border.color: chip.primary || action.activeFocus ? Theme.signal : Theme.hairline

                Mono {
                    id: caption
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 12)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: chip.modelData.label + "  " + chip.modelData.shortcut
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
                        leaf.deckWin.endFill()
                        invoke()
                    }
                    Keys.onEscapePressed: leaf.deckWin.endFill()
                }
            }
        }
    }
}
