import QtQuick
import QtQuick.Layouts
import qs.services

// LiveBarEditor primitive (was an inline component)
Rectangle {
    id: ch
    property string text: ""
    property bool active: false
    signal picked()
    Layout.fillWidth: true; implicitHeight: 18
    color: active ? Theme.signal : (cm.containsMouse ? Theme.elevated : Theme.base)
    border.width: active ? 0 : 1; border.color: Theme.hairline
    EditorLabel { anchors.centerIn: parent; text: ch.text; color: ch.active ? Theme.base : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
    MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
}
