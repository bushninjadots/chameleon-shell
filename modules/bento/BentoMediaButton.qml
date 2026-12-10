import QtQuick
import qs.components
import qs.services

Rectangle {
    id: button
    required property string label
    property string actionName: label
    property bool primary: false
    property bool selected: false
    property bool checkable: false
    readonly property alias focusButton: hit
    signal activated()

    implicitHeight: primary ? 34 : 28
    implicitWidth: caption.implicitWidth + 16
    radius: Theme.radiusMd
    color: hit.pressed ? Theme.base : hit.containsMouse || primary || selected ? Theme.elevated : Theme.surface
    border.width: 1
    border.color: enabled && (selected || primary || hit.activeFocus) ? Theme.signal : Theme.hairline

    BentoLabel {
        id: caption
        anchors.centerIn: parent
        width: Math.min(implicitWidth, button.width - 8)
        horizontalAlignment: Text.AlignHCenter
        text: button.label
        font.pixelSize: Theme.sizeMd
        color: !button.enabled ? Theme.muted : button.selected ? Theme.signalInk : Theme.text
    }

    PanelAction {
        id: hit
        anchors.fill: parent
        label: button.actionName
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.role: button.checkable ? Accessible.CheckBox : Accessible.Button
        Accessible.checked: button.selected
        onActivated: button.activated()
    }
}
