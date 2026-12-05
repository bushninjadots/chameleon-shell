pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components

// QuickSwitch — one HOME quick switch: a settings-row toggle that writes the same key as its canonical control, and
// on a long press opens that control's tab and section (ctx.jumpTo). The tap layer sits above the toggle so a long
// press never also toggles; keyboard focus and Space/Enter still go to the toggle itself.
Item {
    id: sw
    required property var ctx
    property alias label: tog.label
    property alias checked: tog.checked
    property string tab: ""
    property string section: ""
    signal toggled(bool on)

    Layout.fillWidth: true
    implicitWidth: tog.implicitWidth
    implicitHeight: tog.implicitHeight

    TacticalToggle {
        id: tog
        anchors.fill: parent
        settingsRow: true
        Accessible.description: qsTr("Long press to open its full settings")
        onToggled: on => sw.toggled(on)
    }
    Item {
        anchors.fill: parent
        TapHandler {
            gesturePolicy: TapHandler.WithinBounds
            longPressThreshold: 0.5
            onTapped: { tog.forceActiveFocus(Qt.MouseFocusReason); sw.toggled(!tog.checked) }
            onLongPressed: sw.ctx.jumpTo(sw.tab, sw.section)
        }
    }
}
