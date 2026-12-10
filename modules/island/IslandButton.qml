import QtQuick
import qs.services
import qs.components
import qs.modules.bento

// IslandButton — the popups' small outlined button (text + accessible action). `on` = ON state (nominal),
// `selected` = the current choice (signal).
Rectangle {
    id: root
    property alias text: lbl.text
    property alias label: act.label
    property bool on: false
    property bool selected: false
    signal activated()
    readonly property bool keyFocused: act.activeFocus
    function takeFocus() { act.forceActiveFocus(Qt.TabFocusReason) }
    implicitWidth: Math.max(28, lbl.implicitWidth + 14)
    implicitHeight: 24
    radius: Theme.radiusXs
    color: act.containsMouse && root.enabled ? Theme.surface : Theme.base
    border.width: 1
    border.color: act.activeFocus || root.selected ? Theme.signal : root.on ? Theme.nominal : Theme.hairline
    Behavior on color { ColorAnimation { duration: Theme.animMs(110) } }
    BentoLabel {
        id: lbl
        anchors.centerIn: parent
        font.pixelSize: Theme.sizeSm
        color: !root.enabled ? Theme.muted : root.selected ? Theme.signalInk : root.on ? Theme.nominalInk : Theme.text
    }
    PanelAction {
        id: act
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        label: lbl.text
        onActivated: root.activated()
    }
}
