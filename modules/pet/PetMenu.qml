pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// PetMenu — compact right-click action pill hovering above Cham (Stashbox, Feed mode, Climb, Wheel, Camo).
// Also draws a crisp click-through "DROP TO STASH" halo above Cham while StashService.feedMode is active.
PanelWindow {
    id: menu
    required property var pet
    property bool open: false
    property real anchorX: 0

    visible: open || StashService.feedMode
    screen: pet.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    mask: Region { item: menu.open ? card : null }
    WlrLayershell.namespace: "chameleon-pet-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        windows: [menu]
        active: menu.open
        onCleared: menu.open = false
    }

    function showAt(localX) {
        anchorX = localX
        open = true
        card.forceActiveFocus()
    }

    readonly property bool hasPrism: Boolean(Ui.prismItem)
    readonly property var actions: {
        const list = [
            { label: qsTr("STASHBOX"), hint: qsTr("Open saved drops"), run: () => StashService.toggle(null, menu.screen ? menu.screen.name : "") },
            { label: StashService.feedMode ? qsTr("STOP FEEDING") : qsTr("FEED MODE"), hint: qsTr("Drop files onto Cham"), run: () => { if (StashService.feedMode) StashService.feedMode = false; else StashService.feedCham() } },
            { label: qsTr("CLIMB BAR"), hint: qsTr("Perch on top bar"), run: () => Ui.petClimbAsked("bar") }
        ]
        if (menu.hasPrism) list.push({ label: qsTr("PRISM WHEEL"), hint: qsTr("Run the prism"), run: () => Ui.petClimbAsked("hamster") })
        list.push({ label: qsTr("CAMO"), hint: qsTr("Shift colour"), run: () => Ui.petCamoAsked() })
        return list
    }

    // Visual indicator while Feed Mode is active (click-through, sits above Cham's mouth)
    Item {
        id: feedHint
        visible: StashService.feedMode
        x: Math.round(menu.pet.margins.left + menu.pet.phys.x - width / 2)
        y: Math.round((menu.screen ? menu.screen.height : 1080) - menu.pet.margins.bottom - menu.pet.floorH + menu.pet.phys.y - 68)
        width: 112; height: 22
        Rectangle {
            anchors.fill: parent
            radius: 11
            color: Theme.base
            border.width: 1.5
            border.color: Theme.signal
            Text {
                anchors.centerIn: parent
                text: qsTr("DROP TO STASH")
                color: Theme.signal
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Bold
                font.letterSpacing: 0.7
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + 6
            width: 72; height: 72; radius: 36
            color: "transparent"
            border.width: 1.5
            border.color: Theme.signal
            opacity: 0.55
        }
    }

    Rectangle {
        id: card
        visible: menu.open
        width: 156
        height: col.implicitHeight + 10
        x: Math.max(8, Math.min((menu.screen ? menu.screen.width : 1920) - width - 8,
                    Math.round(menu.pet.margins.left + menu.anchorX - width / 2)))
        y: Math.max(8, Math.round((menu.screen ? menu.screen.height : 1080) - menu.pet.margins.bottom - menu.pet.floorH - height + 10))
        radius: Theme.corner(6)
        color: Theme.surface
        border.width: 1
        border.color: Theme.hairline
        focus: true
        Keys.onEscapePressed: menu.open = false

        ColumnLayout {
            id: col
            anchors { fill: parent; margins: 4 }
            spacing: 2
            Repeater {
                model: menu.actions
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    radius: Theme.corner(4)
                    color: rma.containsMouse ? Theme.elevated : "transparent"
                    Text {
                        anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8 }
                        text: row.modelData.label
                        color: rma.containsMouse ? Theme.signal : Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.sizeXs
                        font.weight: Font.Bold
                        font.letterSpacing: 0.6
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: rma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.role: Accessible.MenuItem
                        Accessible.name: row.modelData.label + " — " + row.modelData.hint
                        onClicked: { menu.open = false; row.modelData.run() }
                    }
                }
            }
        }
    }
}
