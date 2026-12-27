pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components

// DeckInspector — the docked right panel of the Inkform deck for the selected row: group, name, blurb,
// the command with <placeholder> chips (TAB / RIGHT steps into them, typing fills the active one, ENTER runs),
// the token anatomy and help (Alt+/ or the Help button loads the tldr page or --help).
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
    readonly property string itId: it ? it.id : ""
    onItIdChanged: { scroller.contentY = 0; autoHelp.restart(); if (!Theme.reducedMotion) settle.restart() }
    Timer { id: settle; interval: 60; onTriggered: unfold.restart() }
    // a tool row held for 350ms loads its help into the empty space below the anatomy (never by starting your own scripts)
    Timer {
        id: autoHelp
        interval: 350
        onTriggered: if (leaf.it && !leaf.isKey && leaf.it.kind !== "ipc" && leaf.it.installed) DeckService.loadHelp(leaf.it, true)
    }
    ParallelAnimation {
        id: unfold
        OpacityAnimator { target: scroller; from: 0.3; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
        NumberAnimation { target: leafSlide; property: "y"; from: 6; to: 0; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
    }

    component Mono: ChamLabel { font.letterSpacing: 0.4 }

    MouseArea { anchors.fill: parent }
    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.surface; stroke: Theme.hairline }
    Loader { anchors.fill: parent; active: leaf.deckWin.rebinding && leaf.it !== null; focus: active; sourceComponent: DeckRebind { deckWin: leaf.deckWin; focus: true } }

    Column {   // nothing selected: what the deck does
        visible: leaf.it === null
        x: 18; y: 18; width: Math.max(0, parent.width - 36)
        spacing: 8
        Mono { text: qsTr("COMMAND DECK"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.2 }
        Mono {
            width: parent.width; wrapMode: Text.WordWrap; font.weight: Font.Medium; color: Theme.textSecondary
            text: qsTr("Keys lists every keybind. Tools and Commands run what you pick. Type to search all three at once. Pin what you use most and it stays on top.")
        }
    }

    Flickable {
        id: scroller
        transform: Translate { id: leafSlide }
        visible: leaf.it !== null && !leaf.deckWin.rebinding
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
            spacing: 8

            Mono { text: leaf.it ? DeckService.sectLabel(leaf.it.group, true) : ""; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Mono { width: parent.width; wrapMode: Text.Wrap; text: leaf.it ? leaf.it.name : ""; font.pixelSize: String(text).length > 28 ? Theme.sizeLg : Theme.sizeXl }
            Mono {
                width: parent.width; wrapMode: Text.WordWrap
                visible: text.length > 0
                text: !leaf.it ? "" : leaf.isKey ? "" : leaf.it.blurb
                color: Theme.textSecondary
                font.weight: Font.Medium
            }

            Mono {
                visible: text !== ""
                width: parent.width; wrapMode: Text.WordWrap
                color: Theme.textSecondary
                text: !leaf.it ? "" : leaf.it.kind === "make" ? qsTr("Pick commands from the list, or type them, and give them one name. They run in order and stop if one fails.")
                    : leaf.it.source === "app" ? (leaf.it.runnable ? qsTr("Enter closes the deck and presses it for you. If you changed this shortcut in %1, it may differ.").arg(leaf.it.app)
                                                                    : qsTr("Press these yourself, one after the other."))
                    : leaf.isKey ? (leaf.it.runnable ? "" : !leaf.it.desc ? qsTr("It has no name in your Hyprland settings, so it only works from its keys.") : qsTr("Only works from its keys, because it can't be undone."))
                    : !leaf.it.installed ? qsTr("Not installed on this computer.")
                    : leaf.it.kind === "ipc" ? qsTr("Happens right away, without a terminal.")
                    : leaf.it.tui ? qsTr("Opens in its own terminal window.")
                    : qsTr("Runs in the drop-down terminal.")
            }
            Mono {
                visible: leaf.phs.some(key => !(leaf.deckWin.values[key] || "").trim())
                width: parent.width; wrapMode: Text.WordWrap
                color: Theme.textSecondary
                text: qsTr("Fill in first: %1").arg(leaf.phs.filter(key => !(leaf.deckWin.values[key] || "").trim()).join(", "))
            }

            // key combos as caps
            Flow {
                visible: leaf.isKey
                width: parent.width; spacing: 6
                Repeater {
                    model: leaf.isKey ? leaf.it.keys : []
                    Row {                // one combo: separate caps, the same style as the list rows
                        id: combo
                        required property string modelData
                        spacing: 4
                        Repeater {
                            model: combo.modelData.split("+").map(k => k.trim()).filter(k => k)
                            Rectangle {
                                id: cap
                                required property string modelData
                                width: Math.max(30, capT.implicitWidth + 14); height: 30; radius: Theme.corner(5)
                                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                                Mono { id: capT; anchors.centerIn: parent; text: cap.modelData; font.pixelSize: Theme.sizeMd }
                            }
                        }
                    }
                }
            }

            Mono {
                visible: leaf.isKey && (leaf.it.was || "") !== ""
                width: parent.width; wrapMode: Text.WordWrap; font.weight: Font.Medium; color: Theme.textSecondary
                text: visible ? qsTr("You changed it here. In your Hyprland settings it is %1.").arg(leaf.it.was.split("+").join(" + ")) : ""
            }
            DeckFamily { leaf: leaf; width: parent.width }

            // the command; placeholders are chips, the active one takes typing
            Flow {
                visible: !leaf.isKey && leaf.it !== null && leaf.it.source !== "chain"
                width: parent.width; spacing: 0
                Mono { text: "$ "; color: Theme.signal; font.pixelSize: Theme.sizeMd }
                Repeater {
                    model: leaf.parts
                    Item {
                        id: part
                        required property string modelData
                        readonly property string ph: /^<.*>$/.test(modelData) ? modelData.slice(1, -1) : ""
                        readonly property int phIndex: ph ? leaf.phs.indexOf(ph) : -1
                        // phIndex is -1 for a moment while the selection changes, and so is fillIndex: without the check the field
                        // of the old row took the keyboard and the search lost every letter after the first
                        readonly property bool active: phIndex >= 0 && leaf.deckWin.fillIndex === phIndex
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
                            color: part.ph ? Theme.nominal : Theme.text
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
                                leaf.deckWin.fillInput = this
                                DeckService.suggest(part.ph, text)
                                Qt.callLater(function() {
                                    if (!part.active) return
                                    const y = part.mapToItem(col, 0, 0).y
                                    if (y < scroller.contentY || y + part.height > scroller.contentY + scroller.height)
                                        scroller.contentY = Math.max(0, Math.min(y, scroller.contentHeight - scroller.height))
                                })
                            }
                            text: leaf.deckWin.values[part.ph] || ""
                            color: Theme.nominal; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
                            onTextEdited: {
                                const v = Object.assign({}, leaf.deckWin.values); v[part.ph] = text; leaf.deckWin.values = v
                                leaf.deckWin.suggestIndex = -1
                                DeckService.suggest(part.ph, text)
                            }
                            Accessible.role: Accessible.EditableText
                            Accessible.name: qsTr("Value for %1").arg(part.ph)
                            Keys.onPressed: e => {
                                const w = leaf.deckWin
                                const sugg = DeckService.suggestions
                                if (e.key === Qt.Key_Down && sugg.length) w.suggestIndex = Math.min(sugg.length - 1, w.suggestIndex + 1)
                                else if (e.key === Qt.Key_Up && sugg.length) w.suggestIndex = Math.max(-1, w.suggestIndex - 1)
                                else if (e.key === Qt.Key_Tab && w.suggestIndex >= 0 && w.suggestIndex < sugg.length) w.acceptSuggestion(sugg[w.suggestIndex])
                                else if (e.key === Qt.Key_Tab) w.fillIndex = (w.fillIndex + 1) % leaf.phs.length
                                else if (e.key === Qt.Key_Backtab) w.fillIndex = (w.fillIndex - 1 + leaf.phs.length) % leaf.phs.length
                                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.runCurrent(e.modifiers & Qt.AltModifier ? "split" : (e.modifiers & Qt.ShiftModifier) !== 0)
                                else if (e.key === Qt.Key_Escape) w.endFill()
                                else return
                                e.accepted = true
                            }
                        }
                    }
                }
            }
            DeckSuggest { deckWin: leaf.deckWin; width: parent.width }

            // the background run of this row (Shift+Enter): live output, then how it ended
            Column {
                visible: leaf.it !== null && DeckService.runId === leaf.it.id
                width: parent.width; spacing: 4; topPadding: 4
                Mono {
                    readonly property int code: DeckService.runCode
                    text: code === -1 ? qsTr("RUNNING IN BACKGROUND…") : code === 0 ? qsTr("✓ DONE")
                        : DeckService.runStopped ? qsTr("STOPPED") : qsTr("[!] FAILED (CODE %1)").arg(code)
                    color: code === 0 ? Theme.nominal : code > 0 && !DeckService.runStopped ? Theme.warning : Theme.textSecondary
                    font.pixelSize: Theme.sizeXs; font.letterSpacing: 1
                }
                Rectangle {
                    width: parent.width; height: outT.implicitHeight + 12; radius: Theme.corner(4)
                    color: Theme.base; border.width: 1; border.color: Theme.hairline
                    Text {
                        id: outT
                        x: 6; y: 6; width: parent.width - 12
                        text: DeckService.runLines.length ? DeckService.runLines.join("\n") : qsTr("(no output yet)")
                        textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere
                        color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeXs
                    }
                }
            }
            Mono { visible: leaf.deckWin.message.length > 0; width: parent.width; wrapMode: Text.WordWrap
                   text: "[!] " + leaf.deckWin.message; color: Theme.warning; font.pixelSize: Theme.sizeXs }

            // anatomy: one row per token, signal tick + explanation
            Column {
                visible: !leaf.isKey && leaf.it && (leaf.it.anatomy || []).length > 0
                width: parent.width; spacing: 6; topPadding: 4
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
            Mono { id: helpHint; visible: !leaf.isKey && leaf.it !== null && leaf.it.source !== "chain" && leaf.it.installed && DeckService.helpFor !== (leaf.it ? leaf.it.id : "") && leaf.it && leaf.it.kind !== "ipc"
                   text: qsTr("Alt+/ looks for help"); color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Text {
                id: helpT
                visible: leaf.it !== null && DeckService.helpFor === leaf.it.id
                width: parent.width
                maximumLineCount: 40
                elide: Text.ElideRight
                text: DeckService.helpLoading ? qsTr("Looking for help…") : DeckService.helpText
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
        }
    }

    Rectangle {   // the help scrolls: fade its cut edge so it never looks clipped by accident
        visible: scroller.visible && scroller.contentHeight > scroller.height + scroller.contentY + 2
        x: scroller.x; y: scroller.y + scroller.height - height; width: scroller.width; height: 28
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0) }
            GradientStop { position: 1.0; color: Theme.surface }
        }
    }
    Rectangle { visible: scroller.visible; x: 18; y: actions.y - 6; width: actions.width; height: 1; color: Theme.hairline }
    DeckActions {
        id: actions
        leaf: leaf
        visible: !leaf.deckWin.rebinding
        x: 18; y: parent.height - height - 10; width: Math.max(0, parent.width - 36)
    }
}
