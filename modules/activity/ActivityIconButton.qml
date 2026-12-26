import QtQuick
import qs.services
import qs.components

// ActivityIconButton — a small sign to press in a pop-up; its plate shows under the pointer.
Rectangle {
    id: btn
    property alias name: icon.name
    property alias label: act.label
    signal activated()
    width: 24; height: 24
    radius: Theme.corner(6)
    color: act.containsMouse ? Theme.elevated : "transparent"
    LineIcon { id: icon; anchors.centerIn: parent; width: 13; height: 13; color: act.containsMouse ? Theme.text : Theme.textSecondary }
    PanelAction { id: act; anchors.fill: parent; hoverEnabled: true; enabled: btn.visible && btn.opacity > 0; cursorShape: Qt.PointingHandCursor; onActivated: btn.activated() }
}
