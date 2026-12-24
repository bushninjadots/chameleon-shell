import QtQuick
import QtQuick.Layouts
import qs.services

// CustomizerDisclosure — a line inside a card that shows or hides the finer controls below it (mouse, Space or Enter).
// The owner binds `visible: moreRow.open` on what it hides.
Item {
    id: row
    property string text: ""
    property string status: ""      // optional ON / OFF at the right edge
    property bool open: false
    function toggle() { row.open = !row.open }

    Layout.fillWidth: true
    implicitHeight: Math.max(24, caption.implicitHeight + 8)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: (row.open ? qsTr("Hide %1") : qsTr("Show %1")).arg(row.text)
    Accessible.onPressAction: row.toggle()
    Keys.onSpacePressed: row.toggle()
    Keys.onReturnPressed: row.toggle()
    Keys.onEnterPressed: row.toggle()

    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(5)
        color: hover.containsMouse ? Theme.elevated : "transparent"
        border.width: row.activeFocus ? 1 : 0
        border.color: Theme.signal
    }
    RowLayout {
        anchors { fill: parent; leftMargin: 4; rightMargin: 4 }
        spacing: 6
        CustomizerLabel { text: row.open ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerLabel { id: caption; Layout.fillWidth: true; text: row.text; color: Theme.text; font.pixelSize: Theme.sizeRead }
        CustomizerLabel { visible: text.length > 0; text: row.status; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    }
    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { row.forceActiveFocus(Qt.MouseFocusReason); row.toggle() }
    }
}
