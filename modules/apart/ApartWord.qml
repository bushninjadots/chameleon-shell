import QtQuick
import qs.services
import qs.components

// ApartWord — something to press on the stage: plain words, with a line around them when `framed`.
Item {
    id: root
    property string text: ""
    property string note: ""
    property string hint: ""
    property bool framed: false
    property bool strong: false
    property bool usable: true
    signal picked()
    readonly property bool hovered: area.containsMouse
    implicitWidth: row.implicitWidth + (framed ? 28 : 8)
    implicitHeight: Math.max(28, row.implicitHeight + (framed ? 14 : 8))
    opacity: usable ? 1 : 0.45
    activeFocusOnTab: usable && visible
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.description: note || hint
    Accessible.onPressAction: if (usable) picked()
    Keys.onReturnPressed: if (usable) picked()
    Keys.onEnterPressed: if (usable) picked()
    Keys.onSpacePressed: if (usable) picked()
    ChameleonTooltip { visible: area.containsMouse && root.hint !== ""; delay: 600; text: root.hint }
    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(root.framed ? 16 : 4)
        color: Qt.alpha(Theme.text, area.pressed ? 0.12 : area.containsMouse ? 0.07 : 0)
        border.width: root.framed || root.activeFocus ? 1 : 0
        border.color: root.activeFocus ? Theme.signal : Qt.alpha(Theme.text, 0.3)
    }
    Row {
        id: row
        x: root.framed ? 14 : 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        Text { id: main; text: root.text; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeText; weight: root.strong ? Font.Bold : Font.Normal } }
        Text { anchors.baseline: main.baseline; visible: root.note !== ""; text: root.note; color: Theme.signal; font { family: Theme.font; pixelSize: Theme.sizeRead } }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.usable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.ignored: true
        onClicked: root.picked()
    }
}
