import QtQuick
import qs.services
import qs.components
import qs.modules.inkwell

// VisualsKey — one of the visualiser screen's buttons that carry words. `on` is a choice that holds, `strong` the one chosen
// out of many.
Item {
    id: key
    property string text: ""
    property string icon: ""
    property string hint: ""
    property bool on: false
    property bool strong: false
    property bool checkable: false
    property bool floor: false                   // a dark ground, where nothing dark lies behind it
    signal picked()
    readonly property real extra: 24 + (key.icon !== "" ? 23 : 0) + (key.checkable ? 16 : 0)      // what is not words
    implicitWidth: Math.ceil(words.implicitWidth) + key.extra
    implicitHeight: 40
    activeFocusOnTab: visible && enabled
    Accessible.role: key.checkable ? Accessible.CheckBox : Accessible.Button
    Accessible.name: key.text
    Accessible.description: key.hint
    Accessible.checkable: key.checkable
    Accessible.checked: key.on
    Accessible.onPressAction: key.picked()
    Keys.onSpacePressed: key.picked()
    Keys.onReturnPressed: key.picked()
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: key.strong ? Theme.text : key.floor ? Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, area.containsMouse ? 0.96 : 0.86)
             : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, area.pressed ? 0.2 : area.containsMouse ? 0.13 : key.on ? 0.1 : 0)
        border.width: key.activeFocus ? 2 : 0
        border.color: Theme.signal
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        LineIcon { visible: key.icon !== ""; anchors.verticalCenter: parent.verticalCenter; width: 15; height: 15; name: key.icon; color: words.color }
        Text {
            id: words
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: key.text
            width: Math.min(implicitWidth, Math.max(0, key.width - key.extra))
            elide: Text.ElideRight
            color: key.strong ? Theme.base : key.checkable && !key.on ? Theme.textSecondary : Theme.text
            font.family: Theme.font
            font.pixelSize: InkwellState.textSub
        }
        Rectangle {                              // on, said without colour alone
            visible: key.checkable
            anchors.verticalCenter: parent.verticalCenter
            width: 8; height: 8; radius: width / 2
            color: key.on ? Theme.nominal : "transparent"
            border.width: 1
            border.color: key.on ? Theme.nominal : Theme.textSecondary
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: key.picked() }
    ChameleonTooltip { visible: area.containsMouse && key.hint !== ""; text: key.hint }
}
