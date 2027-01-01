pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Wayland
import qs.services
import qs.components
import "../../services/deck/DeckRank.js" as Rank

// DeckRebind — "Change keys" and "Give it keys" in the inspector: press the new keys, see whether they are free, use them. While this is
// open Hyprland keeps its shortcuts to itself, so keys that already do something can be pressed too. Plain Enter uses
// the keys, plain Esc leaves; any other press replaces what was pressed before.
FocusScope {
    id: pane
    required property var deckWin
    property var it: null                 // the row, held: the list may rescan while this is open
    property int which: 0                 // which of its combos, when it has several
    property var got: null                // DeckRank.pressed()
    property string trouble: ""
    readonly property var other: got && got.raw ? Rank.holder(DeckService.items, got) : null
    readonly property bool adding: it !== null && it.kind !== "key"      // a command or a chain, which had no keys or was given some here
    readonly property var now: !it ? [] : !adding ? it.keys : DeckService.ownKeys[it.id] ? [DeckService.ownKeys[it.id]] : []
    readonly property bool own: other !== null && it !== null && (other.item.id === it.id || adding && other.item.own === it.id)

    Component.onCompleted: { it = deckWin.current; forceActiveFocus() }
    ShortcutInhibitor { window: pane.deckWin; enabled: pane.visible }

    function use() {
        if (!got || !got.raw || own || DeckKeys.busy) return
        trouble = ""
        if (adding) { if (!other) trouble = DeckService.giveKeys(it, deckWin.values, got); return }      // taken: the line above says by what
        DeckKeys.move(it.desc, it.combos[which], other ? other.raw : got.raw, other !== null)
    }
    Connections {
        target: DeckKeys
        function onFinished(ok, error) {
            DeckService.scan()
            if (ok) pane.deckWin.endRebind()
            else pane.trouble = DeckKeys.why(error)
        }
    }
    Keys.onPressed: e => {
        e.accepted = true
        const bare = !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier))
        if (bare && e.key === Qt.Key_Escape) { deckWin.endRebind(); return }
        if (bare && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { use(); return }
        if (bare && e.key === Qt.Key_Tab && it && !adding && it.combos.length > 1) { which = (which + 1) % it.combos.length; return }
        if (e.isAutoRepeat) return
        const p = Rank.pressed(e.key, e.modifiers, e.nativeScanCode)
        if (p) { got = p; trouble = "" }
    }

    component Mono: ChamLabel { font.letterSpacing: 0.4 }
    component Cap: Rectangle {
        property alias text: capT.text
        width: Math.max(30, capT.implicitWidth + 14); height: 30; radius: Theme.corner(5)
        color: Theme.elevated; border.width: 1; border.color: Theme.outline
        Mono { id: capT; anchors.centerIn: parent; font.pixelSize: Theme.sizeMd }
    }

    Column {
        x: 20; y: 16; width: Math.max(0, parent.width - 40); spacing: 10
        Mono { text: pane.adding && !pane.now.length ? qsTr("Keys for") : qsTr("New keys for"); color: Theme.muted; font.pixelSize: Theme.sizeRead }
        Mono { width: parent.width; wrapMode: Text.Wrap; text: pane.it ? pane.it.name : ""; font.pixelSize: Theme.sizeLg }
        Mono {
            visible: pane.now.length > 1
            text: qsTr("It has several. Which one? (Tab)"); color: Theme.textSecondary; font.weight: Font.Medium
        }
        Flow {
            width: parent.width; spacing: 6
            Repeater {
                model: pane.now
                Rectangle {
                    id: old
                    required property string modelData
                    required property int index
                    readonly property bool on: pane.which === index
                    width: oldT.implicitWidth + 18; height: 26; radius: Theme.corner(5)
                    color: Theme.surface; border.width: 1; border.color: on && pane.now.length > 1 ? Theme.signal : Theme.outline
                    Mono { id: oldT; anchors.centerIn: parent; text: old.modelData.split("+").join(" + "); font.pixelSize: Theme.sizeRead; color: old.on ? Theme.text : Theme.textSecondary }
                    PanelAction { anchors.fill: parent; label: qsTr("Change %1").arg(old.modelData); onActivated: { pane.which = old.index; pane.forceActiveFocus() } }
                }
            }
        }

        Rectangle {
            width: parent.width; height: 96; radius: Theme.corner(8)
            color: Theme.base; border.width: 1; border.color: Theme.signal
            Mono {
                visible: !pane.got || !pane.got.label
                anchors.centerIn: parent
                text: pane.now.length ? qsTr("Press the new keys") : qsTr("Press the keys you want"); color: Theme.textSecondary; font.pixelSize: Theme.sizeMd
            }
            Row {
                anchors.centerIn: parent; spacing: 4
                Repeater { model: pane.got && pane.got.label ? pane.got.label.split("+") : []; Cap { required property string modelData; text: modelData } }
            }
        }
        Mono {
            width: parent.width; wrapMode: Text.WordWrap; font.weight: Font.Medium
            readonly property bool bad: pane.trouble !== "" || pane.got !== null && pane.got.error !== undefined
            text: pane.trouble ? "[!] " + pane.trouble
                : !pane.got ? qsTr("Hold Super, Ctrl or Alt and press a key. Nothing changes until you say so.")
                : pane.got.error === "modifier" ? "[!] " + qsTr("Hold Super, Ctrl or Alt with it. On its own, that key would stop working everywhere else.")
                : pane.got.error ? "[!] " + qsTr("Hyprland can't use that key.")
                : pane.own ? qsTr("Those are its keys already.")
                : pane.other && pane.adding ? qsTr("Taken by “%1”. Pick others, or give that one new keys first.").arg(pane.other.item.name)
                : pane.other ? qsTr("Taken by “%1”. Swap them and that one gets %2.").arg(pane.other.item.name).arg(pane.now[pane.which].split("+").join(" + "))
                : qsTr("Free.")
            color: bad ? Theme.warning : pane.got && !pane.other ? Theme.nominal : Theme.text
        }
    }
    Row {
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: 20; bottomMargin: 10 }
        spacing: 4
        DeckButton {
            visible: pane.got !== null && pane.got.raw !== undefined && !pane.own && !(pane.adding && pane.other)
            primary: true
            text: (pane.other ? qsTr("Swap them") : qsTr("Use these keys")) + "  " + qsTr("Enter")
            onActivated: pane.use()
        }
        DeckButton { text: qsTr("Leave it") + "  " + qsTr("Esc"); onActivated: pane.deckWin.endRebind() }
    }
}
