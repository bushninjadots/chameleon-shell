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
    radius: Theme.corner(6)
    color: act.containsMouse && root.enabled ? Theme.surface : Theme.base
    border.width: 1
    border.color: act.activeFocus || root.selected ? Theme.signal : root.on ? Theme.nominal : Theme.outline
    Behavior on color { ColorAnimation { duration: Theme.animMs(110) } }
    BentoLabel {
        id: lbl
        anchors.centerIn: parent
        font.pixelSize: Theme.sizeRead
        color: !root.enabled ? Theme.muted : root.selected ? Theme.signal : root.on ? Theme.nominal : Theme.text
    }
    PanelAction {
        id: act
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        label: lbl.text
        Accessible.checkable: root.selected || root.on
        Accessible.checked: root.selected || root.on
        onActivated: root.activated()
    }
}
