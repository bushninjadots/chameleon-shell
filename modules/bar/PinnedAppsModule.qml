pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "ModuleCatalog.js" as Catalog

// PinnedAppsModule — 4–5 launchers in one BarWell, using each app's real .desktop icon.
// The list lives in ShellState.layout.pinnedApps; legacy moduleOverrides["<key>"].apps still works.
// Absent means Catalog.defaultPinnedApps; [] hides the module, and an app that is not installed gets no button. Edited in SYS.CFG → BAR → MODULES → PINNED APPS;
// right-clicking a pin (or Menu on the focused pin) opens that editor.
Module {
    id: root

    readonly property var pins: root.chosen.filter(id => AppCatalog.entryFor(id) !== null)
    readonly property var chosen: {
        if (!root.moduleKey) return []
        const shared = ShellState.layout.pinnedApps
        if (Array.isArray(shared)) return Catalog.pinnedApps({ apps: shared })
        const ov = (ShellState.layout.moduleOverrides || {})[root.moduleKey] || {}
        return Catalog.pinnedApps(ov)
    }
    readonly property bool hasPins: root.pins.length > 0
    function editPins() {
        Ui.settingsFocusModule = ""
        Ui.settingsFocusModule = root.moduleKey   // BAR tab opens this module's row expanded (its pin picker)
        Ui.settingsTab = "bar/modules"   // RuntimeCustomizer deep link: BAR tab, MODULES section
        Ui.settingsOpen = true
    }
    implicitWidth: root.hasPins ? well.implicitWidth : 0
    implicitHeight: root.hasPins ? well.implicitHeight : 0
    visible: root.hasPins

    BarWell {
        id: well
        mod: root
        padX: 4

        Grid {
            columns: root.cell ? Math.ceil(Math.sqrt(root.pins.length)) : root.vertical ? 1 : Math.max(1, root.pins.length)
            spacing: 3

            Repeater {
                model: root.pins

                Item {
                    id: slot
                    required property string modelData
                    readonly property var entry: AppCatalog.entryFor(slot.modelData)
                    width: 20
                    height: 20

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.min(root.wellRadius, 5)
                        color: hover.containsMouse || hover.activeFocus ? Theme.elevated : "transparent"
                        border.width: hover.activeFocus ? 1 : 0
                        border.color: Theme.signal
                    }

                    AppIcon {
                        anchors.centerIn: parent
                        appId: slot.modelData
                        entry: slot.entry
                        size: 15
                    }

                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        anchors.margins: -2
                        hoverEnabled: true
                        enabled: !Ui.editMode
                        activeFocusOnTab: !Ui.editMode
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: AppCatalog.labelFor(slot.modelData)
                        Accessible.onPressAction: AppCatalog.launch(slot.modelData)
                        Keys.onSpacePressed: AppCatalog.launch(slot.modelData)
                        Keys.onReturnPressed: AppCatalog.launch(slot.modelData)
                        Keys.onEnterPressed: AppCatalog.launch(slot.modelData)
                        Keys.onMenuPressed: root.editPins()
                        onClicked: mouse => mouse.button === Qt.RightButton ? root.editPins() : AppCatalog.launch(slot.modelData)
                    }

                    BarTip { owner: root; wanted: hover.containsMouse && !hover.pressed; text: qsTr("%1 · right-click to edit pins").arg(AppCatalog.labelFor(slot.modelData)) }
                }
            }
        }
    }
}
