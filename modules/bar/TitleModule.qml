import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components

// TitleModule — the focused window as "CLASS :: title" (from the Neon Noir rail's target readout); the text letter-flips
// in (FlipText) whenever focus or the title changes. An empty workspace shows "SECTOR 02 :: IDLE". Click opens the
// workspace overview. Holds Hypr.windowUsers while on a bar.
Module {
    id: root
    readonly property var monitor: bar ? Hyprland.monitorFor(bar.screen) : null
    readonly property int wsId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    readonly property var win: Hypr.activeWindow
    readonly property bool here: win && win.workspace && win.workspace.id === root.wsId
    readonly property string label: here ? String(win["class"] || "window").toUpperCase() + " :: " + String(win.title || "")
                                         : "SECTOR " + (root.wsId < 10 ? "0" : "") + root.wsId + " :: IDLE"
    readonly property real maxW: root.density === "full" ? 320 : 200
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Focused window: " + root.label + ". Opens the workspace overview"
    Accessible.onPressAction: root.openOverview(true)
    Keys.onSpacePressed: root.openOverview(true)
    Keys.onReturnPressed: root.openOverview(true)

    function openOverview(fromKeyboard) {
        if (root.bar && root.bar.popouts && typeof root.bar.popouts.toggleNamed === "function")
            root.bar.popouts.toggleNamed("overview", Boolean(fromKeyboard))
        else Ui.workspaceOverviewOpen = true
    }

    property bool _held: false
    readonly property bool _want: root.bar !== null && root.visible
    on_WantChanged: { if (_want !== _held) { Hypr.windowUsers += _want ? 1 : -1; _held = _want } }
    Component.onCompleted: { if (_want) { Hypr.windowUsers += 1; _held = true } }
    Component.onDestruction: if (_held) { Hypr.windowUsers -= 1; _held = false }

    BarWell {
        id: well
        mod: root
        padX: 9
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus
        Row {
            visible: !root.vertical
            spacing: Theme.spaceSm
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.density !== "icon"
                text: "TGT"
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.4
                color: root.accentColor
            }
            FlipText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, root.maxW)
                value: root.label
                elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.capitalization: Font.AllUppercase
                color: Theme.text
            }
        }
        FlipText {
            visible: root.vertical
            value: root.here ? String(root.win["class"] || "").slice(0, 3).toUpperCase() : "--"
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
            color: Theme.text
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; enabled: !Ui.editMode; cursorShape: Qt.PointingHandCursor; onClicked: root.openOverview(false) }
}
