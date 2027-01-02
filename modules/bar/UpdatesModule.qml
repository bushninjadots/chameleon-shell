import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// UpdatesModule — pending package updates ("UPDATES 14"; "UPD" on the rails) inside BarWell. Quiet muted 0 when up to date; amber "[!] UPDATES"
// with hazard stripes (and the well's fault border) only when the check itself fails. Left-click / Enter / Space opens the
// Command Deck on the update commands (UPDATE ALL is one ENTER away); right-click checks again. Checks run only while
// this module is shown. Stacks into one column on the left / right rails.
Module {
    id: root

    readonly property bool failed: !UpdatesService.ok   // also when the very first check fails: 0 would read as "up to date"
    readonly property int total: UpdatesService.total
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.failed ? qsTr("Update check failed; right-click to retry") : qsTr("%1 updates pending, open the update commands").arg(root.total)
    Accessible.onPressAction: root.openDeck()
    Keys.onSpacePressed: root.openDeck()
    Keys.onReturnPressed: root.openDeck()

    tip: root.failed ? qsTr("Could not check for updates · right-click to try again")
        : !UpdatesService.checked ? qsTr("Checking for updates")
        : (root.total === 0 ? qsTr("Everything is up to date") : root.total === 1 ? qsTr("1 update waiting · click to install") : qsTr("%1 updates waiting · click to install").arg(root.total)) + qsTr(" · right-click to check again")

    // the deck's updates card has its own button; yay users land on their update command as well
    function openDeck() { Ui.openDeck("COMMANDS", UpdatesService.helper === "yay" ? "yay" : "") }

    UsersDemand { service: UpdatesService; active: root.effectiveVisible }

    BarWell {
        id: well
        mod: root
        fault: root.failed
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical ? 1 : root.failed ? 2 : root.density === "icon" ? 1 : 3
            rowSpacing: 3
            columnSpacing: 4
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
                text: root.vertical ? (root.failed ? "[!]\n" : "") + root.word("New", "UPD") : root.failed ? "[!] " + (root.density === "icon" ? root.word("New", "UPD") : root.word("Updates")) : root.word("Updates")
                horizontalAlignment: Text.AlignHCenter
                baseColor: root.failed ? Theme.warningInk : Theme.textSecondary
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
