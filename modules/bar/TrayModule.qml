pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.services

// TrayModule — Quickshell SystemTray (StatusNotifierItem) bar module.
// Renders docked background app icons inside the bar chassis; left-click activates,
// middle-click secondaryActivate, right-click opens the item's native DBus menu.
Module {
    id: root

    readonly property var trayItems: SystemTray.items.values
    implicitWidth: trayItems.length > 0 ? row.implicitWidth : (Ui.editMode ? emptyLbl.implicitWidth + 8 : 0)

    BarLabel {
        id: emptyLbl
        visible: root.trayItems.length === 0 && Ui.editMode
        anchors.centerIn: parent
        text: "TRAY"
        baseColor: Theme.muted
        font.pixelSize: Theme.sizeXs
        strong: true
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.density === "full" ? 6 : 4

        Repeater {
            model: SystemTray.items

            Item {
                id: slot
                required property SystemTrayItem modelData
                width: 18
                height: 18
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    anchors.fill: parent
                    color: mouse.containsMouse ? Theme.elevated : "transparent"
                    border.width: mouse.containsMouse ? 1 : 0
                    border.color: root.accentName ? root.accentColor : Theme.hairline
                }

                IconImage {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    source: slot.modelData.icon || ""
                    asynchronous: true
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    enabled: !Ui.editMode
                    onClicked: (e) => {
                        if (e.button === Qt.MiddleButton) {
                            slot.modelData.secondaryActivate()
                        } else if (e.button === Qt.RightButton || slot.modelData.onlyMenu) {
                            if (slot.modelData.hasMenu && root.bar) {
                                const pt = slot.mapToItem(null, 0, slot.height)
                                slot.modelData.display(root.bar, Math.round(pt.x), Math.round(pt.y))
                            } else {
                                slot.modelData.activate()
                            }
                        } else {
                            slot.modelData.activate()
                        }
                    }
                }
            }
        }
    }
}
