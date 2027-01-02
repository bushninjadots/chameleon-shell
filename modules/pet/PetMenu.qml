pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// PetMenu — compact right-click action card hovering above Cham (Stashbox, Feed mode, Bar nest, Prism wheel, Camo).
// Also draws a crisp click-through "DROP TO STASH" halo above Cham while StashService.feedMode is active.
PanelWindow {
    id: menu
    required property var pet
    property var perch: null
    property bool open: false
    property real anchorX: 0
    property bool hasBarGap: false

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
        hasBarGap = Boolean(menu.perch && menu.perch.barGap())
        open = true
        card.forceActiveFocus()
    }

    readonly property bool hasPrism: Boolean(Ui.prismItem)
    readonly property var actions: {
        const list = [
            {
                icon: "▣",
                label: qsTr("Stashbox"),
                hint: qsTr("Open saved drops"),
                active: false,
                enabled: true,
                run: () => StashService.toggle(null, menu.screen ? menu.screen.name : "")
            },
            {
                icon: StashService.feedMode ? "●" : "◉",
                label: StashService.feedMode ? qsTr("Stop feeding") : qsTr("Feed mode"),
                hint: StashService.feedMode ? qsTr("Click to finish") : qsTr("Drop files onto Cham"),
                active: StashService.feedMode,
                enabled: true,
                run: () => { if (StashService.feedMode) StashService.feedMode = false; else StashService.feedCham() }
            },
            {
                icon: "▲",
                label: qsTr("Bar nest"),
                hint: menu.hasBarGap ? qsTr("Stroll top bar gap") : qsTr("No free bar gap"),
                active: false,
                enabled: menu.hasBarGap,
                run: () => Ui.petClimbAsked("bar")
            }
        ]
        if (menu.hasPrism) {
            list.push({
                icon: "◎",
                label: qsTr("Prism wheel"),
                hint: qsTr("Run the prism"),
                active: false,
                enabled: true,
                run: () => Ui.petClimbAsked("hamster")
            })
        }
        list.push({
            icon: "◐",
            label: qsTr("Camo"),
            hint: qsTr("Shift colour"),
            active: false,
            enabled: true,
            run: () => Ui.petCamoAsked()
        })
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
            radius: height / 2
            color: Theme.base
            border.width: 1.5
            border.color: Theme.signal
            Text {
                anchors.centerIn: parent
                text: qsTr("Drop to stash")
                color: Theme.signalInk
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Bold
                font.letterSpacing: 0.7
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + 6
            width: 72; height: 72; radius: width / 2
            color: "transparent"
            border.width: 1.5
            border.color: Theme.signal
            opacity: 0.55
        }
    }

    Rectangle {
        id: card
        visible: menu.open
        width: 196
        height: col.implicitHeight + 12
        x: Math.max(8, Math.min((menu.screen ? menu.screen.width : 1920) - width - 8,
                    Math.round(menu.pet.margins.left + menu.anchorX - width / 2)))
        y: Math.max(8, Math.round((menu.screen ? menu.screen.height : 1080) - menu.pet.margins.bottom - menu.pet.floorH - height + 10))
        radius: Theme.corner(6)
        color: Theme.surface
        border.width: 1
        border.color: Theme.outline
        focus: true
        Keys.onEscapePressed: menu.open = false

        ColumnLayout {
            id: col
            anchors { fill: parent; margins: 6 }
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.topMargin: 2
                Layout.bottomMargin: 2
                Text {
                    text: qsTr("Cham // Actions")
                    color: Theme.muted
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeXs
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    Layout.fillWidth: true
                }
                Rectangle {
                    width: 6; height: 6; radius: width / 2
                    color: StashService.feedMode ? Theme.signal : Theme.nominal
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                Layout.bottomMargin: 2
                color: Theme.hairline
            }

            Repeater {
                model: menu.actions
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool isEnabled: row.modelData.enabled !== false
                    readonly property bool isActive: row.modelData.active === true
                    readonly property bool hovered: row.isEnabled && rma.containsMouse
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: Theme.corner(4)
                    opacity: row.isEnabled ? 1.0 : 0.45
                    color: row.hovered ? Theme.elevated
                         : row.isActive ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                         : "transparent"
                    border.width: 1
                    border.color: row.hovered ? Theme.signal
                                : row.isActive ? Theme.signal
                                : Theme.hairline

                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            Layout.alignment: Qt.AlignVCenter
                            radius: Theme.corner(3)
                            color: row.isActive ? Theme.signal
                                 : row.hovered ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                                 : Theme.base
                            border.width: 1
                            border.color: row.hovered || row.isActive ? Theme.signal : Theme.outline

                            Text {
                                anchors.centerIn: parent
                                text: row.modelData.icon
                                color: row.isActive ? Theme.base : row.hovered ? Theme.signalInk : Theme.muted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.sizeSm
                                font.weight: Font.Bold
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.label
                                color: row.hovered || row.isActive ? Theme.signalInk : Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.sizeXs
                                font.weight: Font.Bold
                                font.letterSpacing: 0.6
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.hint
                                color: Theme.muted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.sizeXs
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: rma
                        anchors.fill: parent
                        enabled: row.isEnabled
                        hoverEnabled: true
                        cursorShape: row.isEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        Accessible.role: Accessible.MenuItem
                        Accessible.name: row.modelData.label + " — " + row.modelData.hint
                        onClicked: { menu.open = false; row.modelData.run() }
                    }
                }
            }
        }
    }
}
