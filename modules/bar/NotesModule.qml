import QtQuick
import QtQuick.Layouts
import qs.services

// NotesModule — pen glyph + the count of open to-dos (hidden at 0). Click: the quick capture opens beside the focused window;
// right click: the Notes Side panel; middle click: the full Inkform Notes view. Edit mode: inert (the editor owns clicks).
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: NotesService.openTodos === 1 ? qsTr("Notes, 1 open to-do") : qsTr("Notes, %1 open to-dos").arg(NotesService.openTodos)
    Accessible.onPressAction: root.capture()
    Keys.onSpacePressed: root.capture()
    Keys.onReturnPressed: root.capture()

    function capture() { if (!Ui.editMode) Ui.toggleNoteCapture(root, "") }

    BarWell {
        id: well
        mod: root
        active: Ui.noteCaptureOpen && Ui.noteCaptureAnchor === root
        hovered: hit.containsMouse
        focused: root.activeFocus

        RowLayout {
            spacing: 4
            BarLabel {
                text: "✎"
                baseColor: Theme.text
                font.pixelSize: Theme.sizeMd
            }
            BarLabel {
                visible: NotesService.openTodos > 0 && !root.vertical && root.density !== "icon"
                text: String(NotesService.openTodos)
                baseColor: Theme.text
                font.pixelSize: Theme.sizeSm
            }
        }
    }

    Component.onCompleted: Ui.registerNoteModule(root, true)
    Component.onDestruction: Ui.registerNoteModule(root, false)

    MouseArea {
        id: hit
        anchors.fill: parent
        enabled: !Ui.editMode
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) root.capture()
            else if (mouse.button === Qt.RightButton) Ui.toggleNotesSide()
            else Ui.notesOpen = true
        }
    }
}
