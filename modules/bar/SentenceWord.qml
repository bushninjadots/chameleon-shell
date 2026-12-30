import QtQuick
import qs.services
import qs.components
import qs.modules.island

// SentenceWord — one word of the sentence bar (SentenceModule): plain text before it, the word that is a button, plain text
// after it. It is a module of its own, so its panel hangs under the word (IslandPopupHost).
Module {
    id: word
    required property var part                 // { lead, word, tail, warn } (Sentence.js); null = not in the sentence now
    property string pageKey: ""                // the panel it opens; "" = act() instead
    property url popup: ""
    property string hint: ""
    property bool wheel: false
    signal act()
    signal other()                             // right click
    signal stepped(int dir)
    readonly property bool open: panel.open
    readonly property bool lit: mouse.containsMouse || word.activeFocus || word.open
    readonly property color ink: Theme.prismPrimary

    visible: part !== null
    implicitWidth: part ? row.implicitWidth : 0
    implicitHeight: row.implicitHeight
    activeFocusOnTab: visible && bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: (part ? part.word : "") + (hint ? ". " + hint : "")
    Accessible.onPressAction: word.press()
    Keys.onSpacePressed: word.press()
    Keys.onReturnPressed: word.press()
    tip: pageKey !== "" && bar && bar.popouts ? "" : hint
    function press() { if (Ui.editMode) return; if (word.pageKey !== "") panel.toggle(); else word.act() }

    IslandPopupHost { id: panel; module: word; pageKey: word.pageKey; popup: word.popup }
    Row {
        id: row
        BarLabel { text: word.part ? word.part.lead : ""; baseColor: Theme.textSecondary; font.letterSpacing: 0 }
        BarLabel {
            id: label
            text: word.part ? word.part.word : ""
            strong: true; font.letterSpacing: 0; font.underline: word.lit
            ignoreTextOverride: true
            baseColor: word.part && word.part.warn ? Theme.warning : word.open || word.activeFocus ? Theme.signal
                : Qt.rgba(Theme.text.r * 0.45 + word.ink.r * 0.55, Theme.text.g * 0.45 + word.ink.g * 0.55, Theme.text.b * 0.45 + word.ink.b * 0.55, 1)
            // a word that changes is said again: it comes up into the line (nothing moves under reduced motion)
            transform: Translate { id: rise }
            onTextChanged: if (!Theme.reducedMotion) say.restart()
            ParallelAnimation {
                id: say
                NumberAnimation { target: rise; property: "y"; from: 5; to: 0; duration: Theme.animMs(200); easing.type: Easing.OutCubic }
                NumberAnimation { target: label; property: "opacity"; from: 0.2; to: 1; duration: Theme.animMs(200); easing.type: Easing.OutCubic }
            }
        }
        BarLabel { text: word.part ? word.part.tail : ""; baseColor: Theme.textSecondary; font.letterSpacing: 0 }
    }
    MouseArea {
        id: mouse
        x: label.x - 2; width: label.width + 4; y: -4; height: parent.height + 8
        hoverEnabled: true
        enabled: word.visible && !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.RightButton ? word.other() : word.press()
    }
    WheelStepper { enabled: word.wheel && !Ui.editMode; pxPerStep: 40; onStepped: dir => word.stepped(dir) }
}
