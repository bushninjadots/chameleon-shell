import QtQuick
import qs.services

// StatusMorph (inspiration round 2, R5) — a status word that changes in place: the old word drops out (75 ms),
// the new one drops in from above with a small overshoot. For feedback that belongs where you clicked
// (APPLY -> [··] -> OK / [!] FAIL) instead of a toast. Instant under reduced motion; nothing runs at rest.
Item {
    id: root
    property string text: ""
    property color color: Theme.text
    property alias font: lbl.font
    property alias elide: lbl.elide
    // 1: the old word drops out and the new one drops in (status); -1: shared-axis swap upward (content, R7)
    property int direction: 1
    property string _shown: ""
    property color _shownColor: Theme.text

    implicitWidth: lbl.implicitWidth
    implicitHeight: lbl.implicitHeight
    onTextChanged: { if (Theme.reducedMotion) { swap.stop(); _shown = text; _shownColor = color; shift.y = 0; lbl.opacity = 1 } else swap.restart() }
    onColorChanged: if (!swap.running) _shownColor = color
    Component.onCompleted: { _shown = text; _shownColor = color }

    Text {
        id: lbl
        anchors.verticalCenter: parent.verticalCenter
        width: root.width
        textFormat: Text.PlainText
        text: root._shown
        color: root._shownColor
        font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs }
        transform: Translate { id: shift }
    }

    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { target: shift; property: "y"; to: 5 * root.direction; duration: Theme.animMs(root.direction > 0 ? 75 : 140); easing.type: Easing.InCubic }
            NumberAnimation { target: lbl; property: "opacity"; to: 0; duration: Theme.animMs(root.direction > 0 ? 75 : 140) }
        }
        ScriptAction { script: { root._shown = root.text; root._shownColor = root.color; shift.y = Theme.reducedMotion ? 0 : -6 * root.direction } }
        ParallelAnimation {
            NumberAnimation { target: shift; property: "y"; to: 0; duration: Theme.animMs(root.direction > 0 ? 220 : 180); easing.type: Easing.OutCubic }
            NumberAnimation { target: lbl; property: "opacity"; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
        }
    }
}
