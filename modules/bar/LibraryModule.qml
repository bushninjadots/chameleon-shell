import QtQuick
import qs.services
import qs.components
import qs.modules.island

// Optional bar pill for quick local library access; left-click opens popout, middle/right opens full library overlay.
Module {
    id: root
    readonly property bool open: popupHost.open
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Library, " + LibraryService.localBooks.length + " local books"
    Accessible.onPressAction: toggleDrawer()
    Keys.onSpacePressed: toggleDrawer()
    Keys.onReturnPressed: toggleDrawer()
    function toggleDrawer() { popupHost.toggle() }

    IslandPopupHost { id: popupHost; module: root; pageKey: "library"; popup: Qt.resolvedUrl("../island/LibraryPopup.qml") }

    BarWell {
        id: well
        mod: root
        active: root.open
        fault: LibraryService.error.length > 0
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Row {
            visible: !root.vertical
            spacing: 5
            LineIcon {
                name: "book"
                width: 13; height: 13
                color: LibraryService.error ? Theme.warning : (root.activeFocus ? root.accentColor : Theme.text)
                anchors.verticalCenter: parent.verticalCenter
            }
            BarLabel {
                visible: root.density !== "icon"
                text: "LIB"
                strong: true
                font.pixelSize: Theme.sizeMd
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        LineIcon {
            visible: root.vertical
            anchors.centerIn: parent
            name: "book"
            width: 13; height: 13
            color: root.activeFocus ? root.accentColor : Theme.text
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        enabled: !Ui.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: e => {
            if (e.button === Qt.LeftButton) root.toggleDrawer()
            else Ui.openLibrary("")
        }
    }
}
