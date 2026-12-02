import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services
import qs.modules.island

// InboxModule — received LocalSend files: download glyph + count, click opens the INBOX popup.
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Inbox, %1 received files").arg(InboxService.count)
    Accessible.onPressAction: if (!Ui.editMode) popupHost.toggle()
    Keys.onSpacePressed: popupHost.toggle()
    Keys.onReturnPressed: popupHost.toggle()

    BarWell {
        id: well
        mod: root
        active: popupHost.open
        hovered: hit.containsMouse
        focused: root.activeFocus

        RowLayout {
            spacing: 4
            LineIcon {
                name: "download"
                width: 14
                height: 14
                color: InboxService.receiving ? Theme.nominal : Theme.textSecondary
            }
            Text {
                visible: !root.vertical
                text: String(InboxService.count)
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
            }
        }
    }

    IslandPopupHost {
        id: popupHost
        module: root
        pageKey: ""
        popup: Qt.resolvedUrl("../inbox/InboxPopup.qml")
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: popupHost.toggle()
    }
}
