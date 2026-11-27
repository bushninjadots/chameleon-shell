import QtQuick
import qs.services

// TacticalToggle — labeled tactical switch (Figma: Control/Tactical_Toggle ~106x30, housing 40x18).
// By default autoToggle is false so declarative `checked: Service.prop` bindings are never broken;
// handle `onToggled: (next) => Service.setProp(next)` (or set autoToggle: true for standalone use).
Rectangle {
    id: root

    property string label: ""
    property bool checked: false
    property string onText: "ON"
    property string offText: "OFF"
    property bool autoToggle: false
    property bool interactive: true
    property int paddingX: 10
    property int innerSpacing: 8

    signal toggled(bool nextChecked)
    signal clicked()

    implicitWidth: Math.max(106, contentRow.implicitWidth + paddingX * 2)
    implicitHeight: 30
    radius: 1
    color: mouseArea.containsMouse && interactive ? Theme.surface : Theme.base
    border.width: 1
    border.color: checked ? Theme.textSecondary : Theme.hairline

    Behavior on color { ColorAnimation { duration: 100 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }

    Item {
        anchors.fill: parent
        anchors.leftMargin: root.paddingX
        anchors.rightMargin: root.paddingX

        Row {
            id: contentRow
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.innerSpacing

            Text {
                id: labelText
                visible: root.label.length > 0
                text: root.label
                color: root.checked ? Theme.text : Theme.muted
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm + 1
                font.weight: Font.Bold
                font.features: Theme.fontFeatures
                anchors.verticalCenter: parent.verticalCenter

                Behavior on color { ColorAnimation { duration: 120 } }
            }

            Text {
                id: stateText
                text: root.checked ? root.onText : root.offText
                color: root.checked ? Theme.nominal : Theme.muted
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm - 1
                font.weight: Font.Bold
                font.features: Theme.fontFeatures
                anchors.verticalCenter: parent.verticalCenter

                Behavior on color { ColorAnimation { duration: 120 } }
            }

            // Placeholder item so implicitWidth includes the switch housing + spacing
            Item {
                width: switchHousing.width
                height: switchHousing.height
            }
        }

        // Switch housing right-aligned so the toggle also stretches cleanly to wider columns
        Rectangle {
            id: switchHousing
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 18
            radius: 2
            color: Theme.base
            border.width: 1
            border.color: root.checked ? Theme.nominal : Theme.hairline

            Behavior on border.color { ColorAnimation { duration: 120 } }

            // Active left vertical tick ("|")
            Rectangle {
                width: 2
                height: 8
                radius: 1
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.nominal
                opacity: root.checked ? 1.0 : 0.0

                Behavior on opacity { NumberAnimation { duration: 100 } }
            }

            // Inactive right vertical tick ("|")
            Rectangle {
                width: 1
                height: 8
                x: parent.width - 7
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                opacity: root.checked ? 0.0 : 0.65

                Behavior on opacity { NumberAnimation { duration: 100 } }
            }

            // Sliding pill thumb
            Rectangle {
                id: thumb
                width: 16
                height: 12
                radius: 5
                y: (parent.height - height) / 2
                x: root.checked ? parent.width - width - 3 : 3
                color: root.checked ? Theme.nominal : Theme.muted

                Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 120 } }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            const next = !root.checked
            if (root.autoToggle) root.checked = next
            root.clicked()
            root.toggled(next)
        }
    }
}
