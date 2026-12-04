pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components

// DeckInspector — the 340px leaf that unfolds from the spine for the selected row: group, name, blurb,
// the command with <placeholder> chips (TAB / RIGHT steps into them, typing fills the active one, ENTER runs),
// the token anatomy, help (? loads cached tldr / --help) and one hint line built from what this row can do.
Item {
    id: leaf
    required property var deckWin
    readonly property var it: deckWin.current
    readonly property bool isKey: it !== null && it.kind === "key"
    readonly property var parts: it && !isKey ? String(it.run).split(/(<[a-z0-9_-]+>)/).filter(p => p.length) : []
    readonly property var phs: it ? (it.placeholders || []) : []
    width: 340
    // the leaf hugs its content; CommandDeck caps it at the blade's height
    readonly property real contentHeight: col.implicitHeight + 16 + actions.implicitHeight + 22
    Component.onCompleted: if (!Theme.reducedMotion) unfold.start()
    ParallelAnimation {
        id: unfold
        NumberAnimation { target: leaf; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
    }

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.4; color: Theme.text
    }

    MouseArea { anchors.fill: parent }
    ChamferBox { anchors.fill: parent; cut: 6; fill: Theme.base; stroke: Theme.text }

    Flickable {
        id: scroller
        x: 18; y: 16; width: Math.max(0, parent.width - 36)
        height: Math.max(0, actions.y - y - 10)
        contentWidth: width
        contentHeight: col.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
        Column {
            id: col
            width: scroller.width
            spacing: 8

            Mono { text: leaf.it ? leaf.it.group : ""; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Mono { width: parent.width; wrapMode: Text.WrapAnywhere; text: leaf.it ? leaf.it.name : ""; font.pixelSize: Theme.sizeXl }
            Mono {
                width: parent.width; wrapMode: Text.WordWrap
                visible: text.length > 0
                text: !leaf.it ? "" : leaf.isKey ? "" : leaf.it.installed ? leaf.it.blurb : "[!] " + qsTr("not installed") + (leaf.it.blurb ? " · " + leaf.it.blurb : "")
                color: leaf.it && !leaf.it.installed ? Theme.warning : Theme.textSecondary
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
                width: parent.width; spacing: 6
                Repeater {
                    model: leaf.isKey ? leaf.it.keys : []
                    Rectangle {
                        id: combo
                        required property string modelData
                        width: Math.min(parent.width, comboT.implicitWidth + 12); height: Math.max(24, comboT.implicitHeight + 8)
                        color: "transparent"; border.width: 1; border.color: Theme.hairline
                        Mono {
                            id: comboT
                            anchors.centerIn: parent
                            width: combo.width - 12
                            wrapMode: Text.WrapAnywhere
                            horizontalAlignment: Text.AlignHCenter
                            text: combo.modelData
                            font.pixelSize: Theme.sizeMd
                        }
                    }
                }
            }

            // the command; placeholders are chips, the active one takes typing
            Flow {
                visible: !leaf.isKey
                width: parent.width; spacing: 0
                Mono { text: "$ "; color: Theme.signal; font.pixelSize: Theme.sizeMd }
                Repeater {
                    model: leaf.parts
                    Item {
                        id: part
                        required property string modelData
                        readonly property string ph: /^<.*>$/.test(modelData) ? modelData.slice(1, -1) : ""
                        readonly property int phIndex: ph ? leaf.phs.indexOf(ph) : -1
                        readonly property bool active: ph !== "" && leaf.deckWin.fillIndex === phIndex
                        readonly property string shown: ph ? (leaf.deckWin.values[ph] || modelData) : modelData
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
                            width: Math.max(0, parent.width - x * 2); wrapMode: Text.WrapAnywhere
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
                                Qt.callLater(function() {
                                    if (!part.active) return
                                    const y = part.mapToItem(col, 0, 0).y
                                    if (y < scroller.contentY || y + part.height > scroller.contentY + scroller.height)
                                        scroller.contentY = Math.max(0, Math.min(y, scroller.contentHeight - scroller.height))
                                })
                            }
                            text: leaf.deckWin.values[part.ph] || ""
                            color: Theme.nominal; font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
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
            Mono { id: helpHint; visible: !leaf.isKey && DeckService.helpFor !== (leaf.it ? leaf.it.id : "") && leaf.it && leaf.it.kind !== "ipc"
                   text: qsTr("? for help"); color: Theme.muted; font.pixelSize: Theme.sizeXs }
            Text {
                id: helpT
                visible: leaf.it !== null && DeckService.helpFor === leaf.it.id
                width: parent.width
                maximumLineCount: 22
                elide: Text.ElideRight
                text: DeckService.helpLoading ? qsTr("loading help…") : DeckService.helpText
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                color: Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
        }
    }
    onItChanged: scroller.contentY = 0

    Rectangle { x: 18; y: actions.y - 6; width: actions.width; height: 1; color: Theme.hairline }
    Flow {
        id: actions
        x: 18; y: parent.height - height - 10; width: Math.max(0, parent.width - 36)
        spacing: 4

        Repeater {
            model: {
                const item = leaf.it
                if (!item) return []
                const rows = []
                if (!leaf.isKey && item.installed) {
                    rows.push({ label: qsTr("Run"), shortcut: qsTr("Enter"), fn: () => leaf.deckWin.runCurrent(false) })
                    if (item.kind !== "ipc" && !item.tui)
                        rows.push({ label: qsTr("Background"), shortcut: qsTr("Shift+Enter"), fn: () => leaf.deckWin.runCurrent(true) })
                }
                if (leaf.phs.length)
                    rows.push({ label: qsTr("Fill fields"), shortcut: qsTr("Right Arrow"), fn: () => { leaf.deckWin.endFill(); leaf.deckWin.startFill() } })
                rows.push({ label: qsTr("Copy"), shortcut: qsTr("Alt+Y"), fn: () => DeckService.copy(item, leaf.deckWin.values) })
                rows.push({ label: DeckService.isPinned(item.id) ? qsTr("Unpin") : qsTr("Pin"), shortcut: qsTr("Alt+P"), fn: () => leaf.deckWin.pinCurrent() })
                if (!leaf.isKey && item.kind !== "ipc")
                    rows.push({ label: qsTr("Help"), shortcut: qsTr("Alt+/"), fn: () => DeckService.loadHelp(item) })
                return rows
            }
            delegate: Rectangle {
                id: chip
                required property var modelData
                width: Math.min(actions.width, caption.implicitWidth + 12)
                height: 24
                color: action.containsMouse ? Theme.surface : "transparent"
                border.width: 1
                border.color: action.activeFocus ? Theme.signal : Theme.hairline

                Mono {
                    id: caption
                    anchors.centerIn: parent
                    width: Math.max(0, parent.width - 12)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: chip.modelData.label + " · " + chip.modelData.shortcut
                    font.pixelSize: Theme.sizeXs
                }
                PanelAction {
                    id: action
                    anchors.fill: parent
                    label: chip.modelData.label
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
