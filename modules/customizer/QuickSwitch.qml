pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// QuickSwitch — one HOME quick switch: a recessed settings-row toggle that writes the same key as its
// canonical control, and on a long press (or › click) opens that control's tab and section (ctx.jumpTo).
Rectangle {
    id: sw
    required property var ctx
    property alias label: tog.label
    property alias checked: tog.checked
    // compound switches (Screen frame, Window frames, Visualiser) hand their own reset to the inner toggle
    property alias resetAction: tog.resetAction
    property alias resetOffered: tog.resetOffered
    property string tab: ""
    property string section: ""
    signal toggled(bool on)

    // Keys.forwardTo makes the toggle consult this handler first; unhandled keys still reach the toggle.
    Keys.onPressed: event => {
        if (!sw.tab) return
        const shiftReturn = (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            && (event.modifiers & Qt.ShiftModifier)
        if (shiftReturn || event.key === Qt.Key_Menu) {
            sw.ctx.jumpTo(sw.tab, sw.section)
            event.accepted = true
        }
    }

    Layout.fillWidth: true
    implicitWidth: tog.implicitWidth + 14 + (jmpBtn.visible ? jmpBtn.width + 4 : 0)
    implicitHeight: Math.max(32, tog.implicitHeight + 8)
    radius: Theme.corner(6)
    color: Theme.base
    border.width: 1
    border.color: sw.activeFocus || tog.activeFocus ? Theme.signal : Theme.outline

    Item {
        anchors { fill: parent; leftMargin: 10; rightMargin: 4; topMargin: 4; bottomMargin: 4 }

        TacticalToggle {
            id: tog
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: jmpBtn.visible ? jmpBtn.left : parent.right; rightMargin: jmpBtn.visible ? 4 : 0 }
            settingsRow: true
            Keys.forwardTo: [sw]
            Accessible.description: qsTr("Long press, Shift+Return, Menu or › opens its full settings")
            onToggled: on => sw.toggled(on)
        }
        Item {
            anchors.fill: tog
            Accessible.ignored: true   // the switch has the name
            TapHandler {
                gesturePolicy: TapHandler.WithinBounds
                longPressThreshold: 0.5
                onTapped: eventPoint => {
                    tog.forceActiveFocus(Qt.MouseFocusReason)
                    if (tog.resetAt(eventPoint.position)) tog.resetNow()
                    else tog.activate()
                }
                onLongPressed: sw.ctx.jumpTo(sw.tab, sw.section)
            }
        }
        Rectangle {
            id: jmpBtn
            visible: sw.tab !== ""
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 22
            radius: Theme.corner(4)
            color: jmpMa.containsMouse ? Theme.elevated : "transparent"
            ChameleonTooltip { visible: jmpMa.containsMouse; delay: 400; text: qsTr("Open full settings") }
            CustomizerLabel {
                anchors.centerIn: parent
                text: "›"
                color: jmpMa.containsMouse ? Theme.text : Theme.muted
                font.pixelSize: Theme.sizeText
            }
            MouseArea {
                id: jmpMa
                anchors { fill: parent; leftMargin: -2 }   // 22 px button, 24 px hit area
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Open %1 settings").arg(sw.label)
                onClicked: sw.ctx.jumpTo(sw.tab, sw.section)
            }
        }
    }
}
