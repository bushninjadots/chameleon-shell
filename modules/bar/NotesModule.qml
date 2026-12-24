import QtQuick
import qs.services
import qs.components

// NotesModule — pen glyph + the count of open to-dos (hidden at 0). Click: the quick note opens beside the focused window;
// right click: the notes; middle click: the notes, wide. Edit mode: inert (the editor owns clicks).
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

    tip: (NotesService.openTodos === 1 ? qsTr("Notes, 1 open to-do") : NotesService.openTodos > 1 ? qsTr("Notes, %1 open to-dos").arg(NotesService.openTodos) : qsTr("Notes"))
        + qsTr(" · click for a quick note, right-click for your notes")

    function capture() { if (!Ui.editMode) Ui.toggleNoteCapture(root, "") }

    BarWell {
        id: well
        mod: root
        active: Ui.noteCaptureOpen && Ui.noteCaptureAnchor === root
        hovered: hit.containsMouse
        pressed: hit.pressed
        focused: root.activeFocus

        Grid {
            readonly property bool counted: NotesService.openTodos > 0 && root.density !== "icon"
            columns: root.vertical || !counted ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon { name: "pen"; width: 13; height: 13; color: Theme.text }
            BarLabel {
                visible: parent.counted
                text: String(NotesService.openTodos)
                baseColor: Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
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
