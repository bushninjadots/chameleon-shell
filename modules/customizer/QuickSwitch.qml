pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components

// QuickSwitch — one HOME quick switch: a settings-row toggle that writes the same key as its canonical control, and
// on a long press opens that control's tab and section (ctx.jumpTo). The tap layer sits above the toggle so a long
// press never also toggles; keyboard focus and Space/Enter still go to the toggle itself, while Shift+Return or the
// Menu key opens the full settings (the keyboard counterpart of long press).
Item {
    id: sw
    required property var ctx
    property alias label: tog.label
    property alias checked: tog.checked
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
    implicitWidth: tog.implicitWidth
    implicitHeight: tog.implicitHeight

    TacticalToggle {
        id: tog
        anchors.fill: parent
        settingsRow: true
        Keys.forwardTo: [sw]
        Accessible.description: qsTr("Long press, Shift+Return or the Menu key opens its full settings")
        onToggled: on => sw.toggled(on)
    }
    Item {
        anchors.fill: parent
        TapHandler {
            gesturePolicy: TapHandler.WithinBounds
            longPressThreshold: 0.5
            // through the toggle's own path, so the write records its reset target and honours enabled/interactive;
            // a tap on the visible ↺ glyph resets instead (this layer covers the toggle's own reset MouseArea)
            onTapped: eventPoint => {
                tog.forceActiveFocus(Qt.MouseFocusReason)
                if (tog.resetAt(eventPoint.position)) tog.resetNow()
                else tog.activate()
            }
            onLongPressed: sw.ctx.jumpTo(sw.tab, sw.section)
        }
    }
}
