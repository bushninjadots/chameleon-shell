import QtQuick

// HintTip — the hint beside a control (ChameleonTooltip), made the first time it is asked for: a page holds hundreds of
// controls and you point at a few. Put it in the control it belongs to; not in a layout, where it would take a place.
Loader {
    id: hint
    property bool shown: false
    property string text: ""
    property int delay: 500
    property bool _asked: false
    onShownChanged: if (shown) _asked = true
    Component.onCompleted: if (shown) _asked = true
    active: _asked
    visible: false
    sourceComponent: ChameleonTooltip {
        parent: hint.parent
        visible: hint.shown && hint.status === Loader.Ready
        delay: hint.delay
        text: hint.text
    }
}
