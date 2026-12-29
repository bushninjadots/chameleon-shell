import QtQuick
import qs.services
import qs.components

// SkinButton — a button of the skins view in the colours of the skin you look at, with its key. strong: the thing you came for.
Rectangle {
    id: root
    required property var ink
    property string text: ""
    property string key: ""
    property bool strong: false
    property bool bare: false
    property bool toggle: false
    property bool on: false
    signal clicked()

    implicitWidth: row.implicitWidth + (root.bare ? 16 : 24)
    implicitHeight: Math.max(32, row.implicitHeight + 12)
    radius: Theme.corner(8)
    opacity: root.enabled ? 1 : 0.45
    color: root.strong ? root.ink.text : area.pressed ? root.ink.elevated : area.containsMouse ? root.ink.surface : root.bare || root.toggle ? "transparent" : root.ink.surface
    border.width: root.strong || root.bare || root.toggle ? 0 : 1
    border.color: Qt.rgba(root.ink.text.r, root.ink.text.g, root.ink.text.b, 0.18)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Rectangle {                              // a tick box: the two parts you take from a skin
            visible: root.toggle
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14; radius: Theme.corner(3)
            color: root.on ? root.ink.text : "transparent"
            border.width: 1; border.color: root.on ? root.ink.text : root.ink.muted
            StrokeMark { anchors.centerIn: parent; width: 10; height: 10; visible: root.on; path: "M 1.5 5.2 L 4 7.8 L 8.5 2.4"; weight: 1.6; ink: root.ink.base }
        }
        ChamLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.pixelSize: Theme.sizeLg; font.letterSpacing: 0; font.weight: root.strong ? Font.Bold : Font.Medium
            color: root.strong ? root.ink.base : root.ink.text
        }
        ChamLabel {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.key !== ""
            text: root.key
            font.pixelSize: Theme.sizeSm; font.letterSpacing: 0; font.weight: Font.Normal
            color: root.strong ? root.ink.base : root.ink.muted
        }
    }
    PanelAction {
        id: area
        anchors.fill: parent
        label: root.text
        activeFocusOnTab: false                  // the arrows, Enter and Esc belong to the whole view; every button has its key
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        Accessible.role: root.toggle ? Accessible.CheckBox : Accessible.Button
        Accessible.checkable: root.toggle; Accessible.checked: root.on
        onActivated: root.clicked()
    }
}
