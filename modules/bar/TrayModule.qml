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
                    readonly property bool calling: slot.modelData.status === Status.NeedsAttention
                    readonly property string name: slot.modelData.tooltipTitle || slot.modelData.title || slot.modelData.id || qsTr("Tray app")
                    width: 20
                    height: 20

                    // Only the menu, or nothing else to do: show the menu; otherwise open the app
                    function menu() {
                        if (!slot.modelData.hasMenu || !root.bar) { slot.modelData.activate(); return }
                        const rail = root.bar.vertical === true
                        const pt = slot.mapToItem(null, rail && !root.bar.isRight ? slot.width : 0, rail ? 0 : slot.height)
                        slot.modelData.display(root.bar, Math.round(pt.x), Math.round(pt.y))
                    }
                    function press() { if (slot.modelData.onlyMenu) slot.menu(); else slot.modelData.activate() }

                    Rectangle {
                        visible: mouse.containsMouse || mouse.activeFocus
                        anchors.fill: parent
                        radius: Math.min(root.wellRadius, 6)
                        color: Theme.elevated
                        border.width: 1
                        border.color: mouse.activeFocus ? Theme.signal : (root.accentName ? root.accentColor : Theme.barOutline)
                    }

                    IconImage {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        source: slot.modelData.icon || ""
                        asynchronous: true
                    }

                    Rectangle {   // the app asks for attention
                        visible: slot.calling
                        anchors { right: parent.right; top: parent.top; margins: 1 }
                        width: 5; height: 5; radius: width / 2
                        color: root.accentColor
                    }
                    BarTip {
                        owner: root
                        wanted: mouse.containsMouse && !mouse.pressed
                        text: slot.name + (slot.calling ? qsTr(" wants your attention") : "") + (slot.modelData.hasMenu && !slot.modelData.onlyMenu ? qsTr(" · right-click for its menu") : "")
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
                        Keys.onSpacePressed: slot.press()
                        Keys.onReturnPressed: slot.press()
                        Keys.onEnterPressed: slot.press()
                        Keys.onMenuPressed: slot.menu()
                        Accessible.role: Accessible.Button
                        Accessible.name: slot.name + (slot.calling ? qsTr(", wants your attention") : "")
                        Accessible.onPressAction: slot.press()
                        onClicked: (e) => {
                            if (e.button === Qt.MiddleButton) {
                                slot.modelData.secondaryActivate()
                            } else if (e.button === Qt.RightButton) {
                                slot.menu()
                            } else {
                                slot.press()
                            }
                        }
                        onWheel: w => slot.modelData.scroll(w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x, w.angleDelta.y === 0)
                    }
                }
            }
        }
    }
}
