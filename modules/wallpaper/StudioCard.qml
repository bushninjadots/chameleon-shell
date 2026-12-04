pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// StudioCard — thumbnail tile in WallpaperStudio showing resolution, triage badge, and panel queue index.
Item {
    id: root
    required property var itemData
    required property bool selected
    required property int queuePos          // -1 when not queued for make-panels
    signal selectRequested(string path)
    signal queueToggled(string path)

    readonly property color badgeColor: itemData.status === "pass" ? Theme.nominal
                                      : itemData.status === "upscalable" ? Theme.signal
                                      : itemData.status === "portrait" ? Theme.decor
                                      : Theme.warning
    readonly property string badgeText: itemData.status === "pass" ? "PASS"
                                      : itemData.status === "upscalable" ? "4X"
                                      : itemData.status === "portrait" ? "PORT"
                                      : itemData.status === "small" ? "SMAL" : "BAD"

    width: 146; height: 98
    // Tab reaches each card; Enter/Space selects it, Q (or Insert) adds/removes it from the panel queue
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: itemData.name + " " + itemData.w + "x" + itemData.h
    Accessible.description: root.queuePos >= 0 ? qsTr("In panel queue, position %1. Press Q to remove.").arg(root.queuePos + 1) : qsTr("Press Q to add to the panel queue.")
    Accessible.onPressAction: root.selectRequested(root.itemData.path)
    Keys.onReturnPressed: root.selectRequested(root.itemData.path)
    Keys.onEnterPressed: root.selectRequested(root.itemData.path)
    Keys.onSpacePressed: root.selectRequested(root.itemData.path)
    Keys.onPressed: event => { if (event.key === Qt.Key_Q || event.key === Qt.Key_Insert) { root.queueToggled(root.itemData.path); event.accepted = true } }

    Rectangle {
        anchors.fill: parent; anchors.margins: 3
        radius: 4
        color: cardMa.containsMouse || root.selected ? Theme.elevated : Theme.surface
        border.width: root.selected || root.activeFocus ? 1.5 : 1
        border.color: root.selected || root.activeFocus ? Theme.signal : root.queuePos >= 0 ? Theme.decor : Theme.hairline

        Image {
            anchors { fill: parent; margins: 2; bottomMargin: 18 }
            source: "file://" + root.itemData.path
            sourceSize.width: 220
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            clip: true
        }

        // Status pill (top-left)
        Rectangle {
            x: 5; y: 5; height: 13; width: stLbl.implicitWidth + 8; radius: 2
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.badgeColor
            Text {
                id: stLbl; anchors.centerIn: parent
                text: (root.itemData.dropped ? "DROP·" : "") + root.badgeText
                color: root.badgeColor; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
        }

        // Panel queue button (top-right): click adds/removes from make-panels queue
        Rectangle {
            x: parent.width - width - 5; y: 5; height: 15; width: 20; radius: 2
            color: root.queuePos >= 0 ? Theme.signal : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.86)
            border.width: 1; border.color: root.queuePos >= 0 ? Theme.signal : (qMa.containsMouse ? Theme.text : Theme.hairline)
            Accessible.role: Accessible.Button
            Accessible.name: root.queuePos >= 0 ? ("Remove from panel queue #" + (root.queuePos + 1)) : "Add to panel queue"
            Accessible.onPressAction: root.queueToggled(root.itemData.path)
            Text {
                anchors.centerIn: parent
                text: root.queuePos >= 0 ? ("#" + (root.queuePos + 1)) : "+"
                color: root.queuePos >= 0 ? Theme.base : Theme.textSecondary
                font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
            MouseArea {
                id: qMa; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.queueToggled(root.itemData.path)
            }
        }

        // Bottom metadata bar
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 2 }
            height: 16; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
            Text {
                anchors { left: parent.left; leftMargin: 4; right: dimLbl.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                text: root.itemData.name; elide: Text.ElideMiddle
                color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeXs
            }
            Text {
                id: dimLbl
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                text: root.itemData.w > 0 ? (root.itemData.w + "×" + root.itemData.h) : "—"
                color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            }
        }
    }

    MouseArea {
        id: cardMa
        anchors { fill: parent; topMargin: 22 }
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.selectRequested(root.itemData.path)
    }
}
