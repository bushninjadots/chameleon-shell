pragma ComponentBehavior: Bound
import QtQuick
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
    readonly property real contentHeight: col.implicitHeight + 16 + 56
    Component.onCompleted: if (!Theme.reducedMotion) unfold.start()
    ParallelAnimation {
        id: unfold
        OpacityAnimator { target: leaf; from: 0; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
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
        height: Math.max(0, parent.height - y - 44)
        contentWidth: width
        contentHeight: col.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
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
                        width: comboT.implicitWidth + 12; height: 20
                        color: "transparent"; border.width: 1; border.color: Theme.hairline
                        Mono { id: comboT; anchors.centerIn: parent; text: combo.modelData; font.pixelSize: Theme.sizeMd }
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
                        TextInput {
                            visible: part.active
                            x: 3; width: Math.max(0, parent.width - 6); clip: true; anchors.verticalCenter: parent.verticalCenter
                            focus: part.active
                            onVisibleChanged: if (visible) forceActiveFocus()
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
                        width: parent.width; height: 30
                        Rectangle { x: 4; width: 1; height: 14; color: Theme.signal }
                        Mono { x: 14; text: tok.modelData[0] }
                        Mono { x: 14; y: 15; text: tok.modelData[1]; color: Theme.textSecondary; font.weight: Font.Medium; font.pixelSize: Theme.sizeXs }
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

    // hint rail: only the actions this row supports
    Rectangle { x: 18; y: parent.height - 38; width: parent.width - 36; height: 1; color: Theme.hairline }
    Rectangle { x: 18; y: parent.height - 42; width: 2; height: 8; color: Theme.signal }
    Mono {
        x: 26; y: parent.height - 28; width: parent.width - 44; elide: Text.ElideRight
        color: Theme.textSecondary; font.pixelSize: Theme.sizeXs
        text: !leaf.it ? "" : leaf.isKey ? "ALT+Y COPY · ALT+P PIN · ESC CLOSE"
            : [leaf.it.installed ? "ENTER RUN" : "", leaf.it.installed && leaf.it.kind !== "ipc" && !leaf.it.tui ? "SHIFT+ENTER BG" : "",
               "ALT+Y COPY", DeckService.isPinned(leaf.it.id) ? "ALT+P UNPIN" : "ALT+P PIN",
               leaf.it.kind !== "ipc" ? "? HELP" : "", leaf.phs.length ? "RIGHT FILL" : ""].filter(s => s).join(" · ")
    }
}
