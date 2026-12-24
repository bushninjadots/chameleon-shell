import QtQuick
import qs.services
import qs.components

// BarTip — the hover hint of a bar module (or of one item in it: a tray icon, a pin): what it is and what each click does.
// Bars have room for it inside their own window (ChameleonTooltip). Side rails, corner docks and the folding group's shelf
// are too small to hold it, so there it gets a window of its own beside the item (BarTipWindow).
Item {
    id: tip
    property Module owner: null
    property Item target: parent
    property string text: ""
    property bool wanted: false
    readonly property bool roomy: Window.width >= 320 && Window.height >= 80
    readonly property bool shown: wanted && text !== "" && !Ui.editMode
    anchors.fill: parent
    Accessible.ignored: true

    ChameleonTooltip { visible: tip.shown && tip.roomy; delay: 500; text: tip.text }
    property bool due: false
    onShownChanged: { due = false; if (shown && !roomy) dwell.restart(); else dwell.stop() }
    Component.onCompleted: if (shown && !roomy) dwell.restart()
    Timer { id: dwell; interval: 500; onTriggered: tip.due = true }
    Loader {
        active: tip.shown && tip.due
        sourceComponent: BarTipWindow { owner: tip.owner; target: tip.target; text: tip.text }
    }
}
