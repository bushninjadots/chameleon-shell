pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.services
import qs.components
import "ModuleCatalog.js" as Catalog

// PinnedAppsModule — 4–5 launchers in one BarWell, using each app's real .desktop icon.
// The list lives in ShellState.layout.pinnedApps; legacy moduleOverrides["<key>"].apps still works.
// Absent means Catalog.defaultPinnedApps; [] hides the module. Edited in SYS.CFG → BAR → MODULES → PINNED APPS.
Module {
    id: root

    readonly property var pins: {
        if (!root.moduleKey) return []
        const shared = ShellState.layout.pinnedApps
        if (Array.isArray(shared)) return Catalog.pinnedApps({ apps: shared })
        const ov = (ShellState.layout.moduleOverrides || {})[root.moduleKey] || {}
        return Catalog.pinnedApps(ov)
    }
    readonly property bool hasPins: root.pins.length > 0
    implicitWidth: root.hasPins ? well.implicitWidth : 0
    implicitHeight: root.hasPins ? well.implicitHeight : 0
    visible: root.hasPins

    BarWell {
        id: well
        mod: root
        padX: 4

        Row {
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
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.Button
                        Accessible.name: AppCatalog.labelFor(slot.modelData)
                        Accessible.onPressAction: AppCatalog.launch(slot.modelData)
                        Keys.onSpacePressed: AppCatalog.launch(slot.modelData)
                        Keys.onReturnPressed: AppCatalog.launch(slot.modelData)
                        onClicked: AppCatalog.launch(slot.modelData)
                    }

                    Controls.ToolTip.visible: hover.containsMouse
                    Controls.ToolTip.delay: 500
                    Controls.ToolTip.text: AppCatalog.labelFor(slot.modelData)
                }
            }
        }
    }
}
