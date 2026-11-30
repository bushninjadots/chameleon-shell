import QtQuick
import qs.services
import qs.components

// DeckSearch — KEYS | TOOLS | COMMANDS strip and the "> _" prompt. All deck keys are handled here, because the
// prompt keeps focus: typing filters; letter actions need Alt so typing never triggers them.
Column {
    id: s
    required property var deckWin
    spacing: 10
    function focusInput() { input.forceActiveFocus() }

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.6; color: Theme.text
    }

    Row {
        spacing: 4
        Repeater {
            model: DeckService.tabs
            Item {
                id: tab
                required property string modelData
                readonly property bool on: Ui.deckTab === modelData && s.deckWin.query === ""
                width: tabT.implicitWidth + 12; height: 18
                Rectangle { anchors.fill: parent; visible: tab.on; color: Theme.signal }
                Mono { id: tabT; anchors.centerIn: parent; text: tab.modelData; font.pixelSize: Theme.sizeXs
                       color: tab.on ? Theme.base : Theme.textSecondary }
                MouseArea {
                    anchors.fill: parent
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Show %1").arg(tab.modelData)
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Ui.deckTab = tab.modelData; Ui.deckQuery = ""; input.forceActiveFocus() }
                }
            }
        }
    }

    Item {
        width: s.width; height: 20
        Mono { id: caret; text: ">"; color: Theme.signal; font.pixelSize: Theme.sizeMd; anchors.verticalCenter: parent.verticalCenter }
        TextInput {
            id: input
            x: 16; width: parent.width - 16 - count.implicitWidth - 6
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
            font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeMd
            clip: true
            text: s.deckWin.query
            onTextChanged: if (Ui.deckQuery !== text) Ui.deckQuery = text
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Filter keys, tools and commands")

            Keys.onPressed: e => {
                const w = s.deckWin, alt = e.modifiers & Qt.AltModifier, ctrl = e.modifiers & Qt.ControlModifier
                if (e.key === Qt.Key_Escape) { if (text) Ui.deckQuery = ""; else w.close() }
                else if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_J)) w.move(1)
                else if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_K)) w.move(-1)
                else if (e.key === Qt.Key_PageDown) w.jumpGroup(1)
                else if (e.key === Qt.Key_PageUp) w.jumpGroup(-1)
                else if (e.key === Qt.Key_Home && !text) w.sel = 0
                else if (e.key === Qt.Key_End && !text) w.sel = Math.max(0, w.rows.length - 1)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.runCurrent(e.modifiers & Qt.ShiftModifier)
                // empty prompt: Tab cycles tabs. With a query (or RIGHT at the end of it), Tab steps into <placeholders>
                else if (e.key === Qt.Key_Tab && !text) w.cycleTab(1)
                else if ((e.key === Qt.Key_Tab || (e.key === Qt.Key_Right && cursorPosition === text.length)) && w.current && (w.current.placeholders || []).length) w.startFill()
                else if (e.key === Qt.Key_Backtab && !text) w.cycleTab(-1)
                else if (alt && e.key === Qt.Key_Y) DeckService.copy(w.current, w.values)
                else if (alt && e.key === Qt.Key_P) DeckService.togglePin(w.current ? w.current.id : "")
                else if ((alt && e.key === Qt.Key_Slash) || (e.text === "?" && !text)) DeckService.loadHelp(w.current)
                else if (alt && e.key >= Qt.Key_1 && e.key <= Qt.Key_3) Ui.deckTab = DeckService.tabs[e.key - Qt.Key_1]
                else return
                e.accepted = true
            }
        }
        Mono {
            visible: !input.text
            x: 16; anchors.verticalCenter: parent.verticalCenter
            text: qsTr("Search keys, tools, commands"); color: Theme.textSecondary; font.weight: Font.Medium
        }
        Mono {
            id: count
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            text: DeckService.scanning && !DeckService.items.length ? "SCAN…" : s.deckWin.rows.length
            color: Theme.muted; font.pixelSize: Theme.sizeXs
        }
    }

    Rectangle { width: s.width; height: 1; color: Theme.hairline }
}
