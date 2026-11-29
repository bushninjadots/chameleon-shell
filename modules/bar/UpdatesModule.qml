import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// UpdatesModule — pending package updates ("UPD 14"). Quiet muted "UPD 0" when up to date; amber "[!] UPD"
// with hazard stripes only when the check itself fails. Left-click opens the Command Deck on the ARCH // UPD
// commands (UPGRADE is one ENTER away); right-click checks again. Checks run only while this module is shown.
Module {
    id: root
    UsersDemand { service: UpdatesService; active: root.visible }

    readonly property bool failed: UpdatesService.checked && !UpdatesService.ok
    readonly property int total: UpdatesService.total
    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        BarLabel {
            anchors.verticalCenter: parent.verticalCenter
            text: root.failed ? "[!] UPD" : "UPD"
            baseColor: root.failed ? Theme.warning : Theme.textSecondary
            font.pixelSize: Theme.sizeSm
            strong: true
        }
        BarLabel {
            visible: !root.failed && root.density !== "icon"
            anchors.verticalCenter: parent.verticalCenter
            text: UpdatesService.checking && !UpdatesService.checked ? "··" : String(root.total)
            baseColor: root.total > 0 ? Theme.text : Theme.muted
            font.pixelSize: Theme.sizeSm
            strong: root.total > 0
        }
        HazardBar {
            visible: root.failed
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 18; implicitHeight: 10
            variant: "warning"; stripeWidth: 2; stripeGap: 3
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right / middle
    MouseArea {
        anchors.fill: parent
        Accessible.role: Accessible.Button
        Accessible.name: root.failed ? qsTr("Update check failed; right-click to retry") : qsTr("%1 updates pending").arg(root.total)
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.RightButton) UpdatesService.refresh()
            else Ui.openDeck("COMMANDS", "yay")
        }
    }
}
