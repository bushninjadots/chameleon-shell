pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// HubToggle — one quick-setting button (sandbox .hub-toggles button): glyph, bold name, mono state line. ON paints
// the glyph nominal at full strength; OFF leaves it at 68 % secondary ink. A fault line (sub starting "[!]") uses
// the warning ink. Busy / unavailable controls are disabled. `more` (the detail panel's accessible name) adds a
// chevron on the right that emits opened(); a long press on the tile does the same.
Item {
    id: tog
    property string icon: ""
    property string title: ""
    property string sub: ""
    property bool on: false
    property string more: ""
    signal toggled()
    signal opened()

    readonly property bool fault: tog.sub.indexOf("[!]") === 0
    implicitHeight: 40
    opacity: enabled ? 1 : 0.43

    Row {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - (chev.visible ? chev.width + 4 : 0)
        spacing: 9
        HubIcon {
            anchors.verticalCenter: parent.verticalCenter
            width: 19; height: 19
            name: tog.icon
            color: tog.on ? Theme.nominal : hit.containsMouse || hit.activeFocus ? Theme.text : Theme.textSecondary
            opacity: tog.on ? 1 : 0.68
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 28
            HubText {
                width: parent.width
                text: tog.title
                font.pixelSize: Theme.sizeLg
                font.weight: Font.DemiBold
            }
            HubText {
                width: parent.width
                text: tog.sub
                color: tog.fault ? Theme.warning : Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
            }
        }
    }
    PanelAction {
        id: hit
        width: tog.width - (chev.visible ? chev.width + 4 : 0)
        height: tog.height
        hoverEnabled: true
        enabled: tog.enabled
        label: tog.title
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.CheckBox
        Accessible.checkable: true
        Accessible.checked: tog.on
        Accessible.description: tog.sub
        onActivated: tog.toggled()
        // only tiles with a detail panel claim the long press; elsewhere it must stay a click (an accepted pressAndHold eats it)
        onPressAndHold: mouse => { if (tog.more !== "") tog.opened(); else mouse.accepted = false }
    }
    HubButton {
        id: chev
        visible: tog.more !== ""
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 26
        icon: "right"
        label: tog.more
        onClicked: tog.opened()
    }
}
