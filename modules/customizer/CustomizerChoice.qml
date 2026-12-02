import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services

Rectangle {
    id: ch
    property string text: ""
    property bool active: false
    property string hint: ""
    signal picked()

    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Accessible.name: hint || text
    Accessible.onPressAction: if (enabled) picked()
    Keys.onSpacePressed: if (ch.enabled) picked()
    Keys.onReturnPressed: if (ch.enabled) picked()
    Keys.onEnterPressed: if (ch.enabled) picked()
    opacity: enabled ? 1 : 0.5
    Controls.ToolTip.visible: m.containsMouse && (hint.length > 0 || caption.truncated)
    Controls.ToolTip.delay: 500
    Controls.ToolTip.text: hint || text

    Layout.fillWidth: true
    implicitHeight: 21
    color: active ? Theme.signal : (m.pressed ? Theme.surface : m.containsMouse ? Theme.elevated : "transparent")
    border.width: activeFocus || !active ? 1 : 0
    border.color: activeFocus ? (active ? Theme.text : Theme.signal) : Theme.hairline

    CustomizerLabel {
        id: caption
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: ch.text
        color: ch.active ? Theme.base : Theme.textSecondary   // interactive label: textSecondary, not muted (contrast)
        font.pixelSize: Theme.sizeSm
    }
    MouseArea {
        id: m
        anchors.fill: parent
        enabled: ch.enabled
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { ch.forceActiveFocus(Qt.MouseFocusReason); ch.picked() }
    }
}
