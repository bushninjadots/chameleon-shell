pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// DeckHeader — micro header (COMMAND DECK + KEYS | TOOLS | COMMANDS | HISTORY with counts), the orb slot and the large
// display prompt. Every deck key is handled here, because the prompt keeps focus: typing filters; letter actions
// need Alt so typing never triggers them. DeckInk reads promptY / promptH / inputX to place the orb and letter bursts.
Column {
    id: s
    required property var deckWin
    spacing: 6
    readonly property alias cursorPosition: input.cursorPosition
    readonly property real promptY: promptRow.y
    readonly property real promptH: promptRow.height
    readonly property real inputX: input.x
    readonly property int promptSize: Math.round(Theme.sizeXl * 1.35)
    readonly property bool history: Ui.deckTab === "HISTORY"      // searched on its own
    function focusInput() { input.forceActiveFocus() }

    component Mono: ChamLabel { font.letterSpacing: 0.8 }

    Item {
        width: s.width; height: 26
        Rectangle { y: 9; width: 8; height: 8; radius: 4; color: Theme.prismPrimary }
        Mono {
            x: 16; anchors.verticalCenter: parent.verticalCenter
            text: s.deckWin.assign ? qsTr("Command deck · New shortcut") : !s.deckWin.query ? qsTr("Command deck")
                : s.history ? qsTr("Command deck · Searching what you ran") : qsTr("Command deck · Searching all tabs")
            color: Theme.onTint(Theme.prismPrimary, 0); font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.4
        }
        Rectangle {   // one plate slides between the tabs; hidden while a query searches all of them
            readonly property Item on: tabRep.count ? tabRep.itemAt(Math.max(0, DeckService.tabs.indexOf(Ui.deckTab))) : null
            x: tabsRow.x + (on ? on.x : 0); y: tabsRow.y
            width: on ? on.width : 0; height: 26; radius: Theme.corner(6)
            opacity: (s.deckWin.query === "" || s.history) && on ? 1 : 0
            color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
            border.width: 1; border.color: Theme.signal
            Behavior on x { NumberAnimation { duration: Theme.animQuick; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: Theme.animQuick; easing.type: Easing.OutCubic } }
        }
        Row {
            id: tabsRow
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
                id: tabRep
                model: DeckService.tabs
                Item {
                    id: tab
                    required property string modelData
                    required property int index
                    readonly property bool on: Ui.deckTab === modelData && (s.deckWin.query === "" || s.history)
                    width: tabT.implicitWidth + 20; height: 26
                    Rectangle {
                        anchors.fill: parent; radius: Theme.corner(6)
                        visible: tabHit.containsMouse && !tab.on
                        color: Theme.surface
                    }
                    Mono {
                        id: tabT
                        anchors.centerIn: parent
                        text: tab.modelData + "  " + DeckService.count(tab.modelData)
                        font.pixelSize: Theme.sizeRead
                        color: tab.on ? Theme.text : Theme.textSecondary
                    }
                    MouseArea {
                        id: tabHit
                        anchors.fill: parent
                        hoverEnabled: true
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Show %1 (Alt+%2)").arg(tab.modelData).arg(tab.index + 1)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { Ui.deckTab = tab.modelData; Ui.deckQuery = ""; input.forceActiveFocus() }
                    }
                }
            }
        }
    }

    Item {
        id: promptRow
        width: s.width; height: 56
        // x 0..56 is the orb's slot (DeckInk draws it)
        TextInput {
            id: input
            x: 64; width: parent.width - x - (viewSwitch.visible ? viewSwitch.width : count.implicitWidth) - 12
            anchors.verticalCenter: parent.verticalCenter
            clip: true; cursorVisible: false
            color: Theme.text
            selectionColor: Qt.rgba(Theme.prismPrimary.r, Theme.prismPrimary.g, Theme.prismPrimary.b, 0.30); selectedTextColor: Theme.text
            font.family: Theme.fontDisplay; font.pixelSize: s.promptSize; font.weight: Font.Medium; font.letterSpacing: -0.4
            text: s.deckWin.query
            onTextChanged: if (Ui.deckQuery !== text) Ui.deckQuery = text
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Filter keys, tools and commands")

            Keys.onPressed: e => {
                const w = s.deckWin, alt = e.modifiers & Qt.AltModifier, ctrl = e.modifiers & Qt.ControlModifier
                if (e.key === Qt.Key_Escape) { if (text) Ui.deckQuery = ""; else if (w.assign) w.assign = null; else w.close() }
                else if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_J)) w.move(1)
                else if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_K)) w.move(-1)
                else if (e.key === Qt.Key_PageDown) w.jumpGroup(1)
                else if (e.key === Qt.Key_PageUp) w.jumpGroup(-1)
                else if (e.key === Qt.Key_Home && !text) w.select(0)
                else if (e.key === Qt.Key_End && !text) w.select(w.rows.length - 1)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) w.runCurrent(e.modifiers & Qt.AltModifier ? "split" : (e.modifiers & Qt.ShiftModifier) !== 0)
                // empty prompt: Tab cycles tabs. With a query (or RIGHT at the end of it), Tab steps into <placeholders>
                else if (e.key === Qt.Key_Tab && !text) w.cycleTab(1)
                else if ((e.key === Qt.Key_Tab || (e.key === Qt.Key_Right && cursorPosition === text.length)) && w.current && (w.current.placeholders || []).length) w.startFill()
                else if (e.key === Qt.Key_Backtab && !text) w.cycleTab(-1)
                else if (alt && e.key === Qt.Key_Y) DeckService.copy(w.current, w.values)
                else if (alt && e.key === Qt.Key_P) w.pinCurrent()
                else if (alt && e.key === Qt.Key_E) w.startRebind()
                else if (alt && e.key === Qt.Key_A) w.addToChain()
                else if (alt && e.key === Qt.Key_K) { Ui.deckTab = "KEYS"; Ui.deckQuery = ""; w.keyMap = !w.keyMap }
                else if ((alt && e.key === Qt.Key_Slash) || (e.text === "?" && !text)) DeckService.loadHelp(w.current)
                else if (alt && e.key >= Qt.Key_1 && e.key <= Qt.Key_4) Ui.deckTab = DeckService.tabs[e.key - Qt.Key_1]
                else return
                e.accepted = true
            }
        }
        Rectangle {        // 2px ink caret
            width: 2; height: s.promptSize + 4; anchors.verticalCenter: parent.verticalCenter
            x: input.x + Math.min(input.width - 2, Math.max(0, input.cursorRectangle.x))
            color: Theme.prismPrimary; visible: input.activeFocus && input.selectedText.length === 0
            Behavior on x { enabled: !Theme.reducedMotion; NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
        }
        Text {
            visible: !input.text
            x: input.x; anchors.verticalCenter: parent.verticalCenter
            width: input.width; elide: Text.ElideRight
            text: s.deckWin.assign ? qsTr("What should %1 do?").arg(s.deckWin.assign.label.split("+").join(" + ")) : s.history ? qsTr("Search what you ran…") : qsTr("Search keys, tools and commands…")
            color: Theme.muted; font: input.font
        }
        DeckViewSwitch {
            id: viewSwitch
            visible: Ui.deckTab === "KEYS" && !input.text
            deckWin: s.deckWin
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            onPicked: input.forceActiveFocus()
        }
        Mono {
            id: count
            visible: !viewSwitch.visible
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            text: DeckService.scanning && !DeckService.items.length ? qsTr("Looking…") : s.deckWin.query ? qsTr("%1 found").arg(s.deckWin.rows.length) : ""
            color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
        }
    }

    Rectangle {
        width: s.width; height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
