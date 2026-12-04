import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// UpdatesModule — pending package updates ("UPD 14") inside BarWell. Quiet muted "UPD 0" when up to date; amber "[!] UPD"
// with hazard stripes (and the well's fault border) only when the check itself fails. Left-click / Enter / Space opens the
// Command Deck on the ARCH // UPD commands (UPGRADE is one ENTER away); right-click checks again. Checks run only while
// this module is shown. Stacks into one column on the left / right rails.
Module {
    id: root

    readonly property bool failed: UpdatesService.checked && !UpdatesService.ok
    readonly property int total: UpdatesService.total
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.failed ? qsTr("Update check failed; right-click to retry") : qsTr("%1 updates pending, open the update commands").arg(root.total)
    Accessible.onPressAction: root.openDeck()
    Keys.onSpacePressed: root.openDeck()
    Keys.onReturnPressed: root.openDeck()

    function openDeck() { Ui.openDeck("COMMANDS", "yay") }

    UsersDemand { service: UpdatesService; active: root.effectiveVisible }

    BarWell {
        id: well
        mod: root
        fault: root.failed
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : 4
            rowSpacing: 3
            columnSpacing: 5
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                visible: !root.failed && (!root.vertical || root.density === "icon")
                name: "download"
                width: 13; height: 13
                color: root.total > 0 ? Theme.text : Theme.textSecondary
            }
            BarLabel {
                visible: root.failed || root.density !== "icon"
                text: root.failed ? "[!] UPD" : "UPD"
                baseColor: root.failed ? Theme.warning : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
            BarLabel {
                visible: !root.failed && root.density !== "icon"
                text: UpdatesService.checking && !UpdatesService.checked ? "··" : String(root.total)
                baseColor: root.total > 0 ? Theme.text : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: root.total > 0
            }
            HazardBar {
                visible: root.failed
                implicitWidth: root.vertical ? 14 : 18; implicitHeight: root.vertical ? 8 : 10
                variant: "warning"; stripeWidth: 2; stripeGap: 3
            }
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.RightButton ? UpdatesService.refresh() : root.openDeck()
    }
}
