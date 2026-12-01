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
    property string _shown: ""
    property color _shownColor: Theme.text

    implicitWidth: lbl.implicitWidth
    implicitHeight: lbl.implicitHeight
    onTextChanged: swap.restart()
    onColorChanged: if (!swap.running) _shownColor = color
    Component.onCompleted: { _shown = text; _shownColor = color }

    Text {
        id: lbl
        anchors.verticalCenter: parent.verticalCenter
        text: root._shown
        color: root._shownColor
        font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs }
        transform: Translate { id: shift }
    }

    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { target: shift; property: "y"; to: 5; duration: Theme.animMs(75); easing.type: Easing.InCubic }
            NumberAnimation { target: lbl; property: "opacity"; to: 0; duration: Theme.animMs(75) }
        }
        ScriptAction { script: { root._shown = root.text; root._shownColor = root.color; shift.y = Theme.reducedMotion ? 0 : -5 } }
        ParallelAnimation {
            NumberAnimation { target: shift; property: "y"; to: 0; duration: Theme.animMs(220); easing.type: Easing.OutBack }
            NumberAnimation { target: lbl; property: "opacity"; to: 1; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
        }
    }
}
