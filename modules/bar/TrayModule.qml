pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.services
import qs.components

// TrayModule — Quickshell SystemTray (StatusNotifierItem) wrapped in BarWell.
Module {
    id: root

    readonly property var trayItems: SystemTray.items.values
    implicitWidth: trayItems.length > 0 || Ui.editMode ? well.implicitWidth : 0
    implicitHeight: root.vertical ? (trayItems.length > 0 || Ui.editMode ? well.implicitHeight : 0) : 24

    BarWell {
        id: well
        mod: root
        padX: 6
        visible: root.trayItems.length > 0 || Ui.editMode

        Grid {
            columns: root.vertical ? 1 : Math.max(1, root.trayItems.length + (Ui.editMode ? 1 : 0))
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            spacing: root.density === "full" ? 6 : 4

            LineIcon {
                visible: root.trayItems.length === 0 && Ui.editMode
                name: "tray"
                width: 13
                height: 13
                color: Theme.muted
            }

            Repeater {
                model: SystemTray.items

                Item {
                    id: slot
                    required property SystemTrayItem modelData
                    width: 20
                    height: 20

                    Rectangle {
                        visible: mouse.containsMouse || mouse.activeFocus
                        anchors.fill: parent
                        radius: Math.min(root.wellRadius, 6)
                        color: Theme.elevated
                        border.width: 1
                        border.color: mouse.activeFocus ? Theme.signal : (root.accentName ? root.accentColor : Theme.hairline)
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
                        anchors.margins: -2
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        enabled: !Ui.editMode
                        activeFocusOnTab: enabled
                        Keys.onSpacePressed: slot.modelData.activate()
                        Keys.onReturnPressed: slot.modelData.activate()
                        Keys.onEnterPressed: slot.modelData.activate()
                        Accessible.role: Accessible.Button
                        Accessible.name: slot.modelData.title || slot.modelData.id || "System tray item"
                        Accessible.onPressAction: slot.modelData.activate()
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
}
