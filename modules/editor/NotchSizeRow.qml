pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// NotchSizeRow — one precise sizing control for the selected notch: label, − / value / +, mouse wheel on the value.
// Shift (wheel) steps by 1 px. stepped(delta) carries px; the toolbar clamps it through NotchSize.step.
RowLayout {
    id: row
    property string label: ""
    property string value: ""
    property real stepPx: 10
    property string hint: ""
    signal stepped(real delta)
    spacing: 3

    EditorLabel { text: row.label; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 50 }
    EditorChip {
        text: "−"; Layout.fillWidth: false; implicitWidth: 26
        hint: qsTr("Smaller %1").arg(row.hint)
        onPicked: row.stepped(-row.stepPx)
    }
    Rectangle {
        Layout.preferredWidth: 56; Layout.preferredHeight: 24
        radius: Theme.corner(4); color: "transparent"
        border.width: 1; border.color: wheelHover.hovered ? Theme.signal : Theme.outline
        Accessible.role: Accessible.SpinBox
        Accessible.name: row.label + " " + row.value
        EditorLabel { anchors.centerIn: parent; text: row.value; color: Theme.text; font.pixelSize: Theme.sizeRead }
        HoverHandler { id: wheelHover }
        WheelStepper {
            cooldownMs: 0
            onStepped: dir => row.stepped(dir * ((point.modifiers & Qt.ShiftModifier) ? 1 : row.stepPx))
        }
    }
    EditorChip {
        text: "+"; Layout.fillWidth: false; implicitWidth: 26
        hint: qsTr("Larger %1").arg(row.hint)
        onPicked: row.stepped(row.stepPx)
    }
}
