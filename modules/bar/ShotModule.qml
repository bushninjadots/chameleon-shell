import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// ShotModule — screenshot trigger inside BarWell. Left-click / Enter / Space: drag a region; right-click: the whole focused
// screen; middle-click: the focused window. The capture toast follows (OPEN · COPY PATH · EDIT · LENS).
// Stacks into one column on the left / right rails.
Module {
    id: root
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Screenshot: click region, right-click screen, middle-click window")
    Accessible.onPressAction: root.shot("region")
    Keys.onSpacePressed: root.shot("region")
    Keys.onReturnPressed: root.shot("region")

    tip: qsTr("Screenshot · click for an area, right-click for the screen, middle-click for the window")

    function shot(mode) { CaptureService.shot(mode, 120) }

    BarWell {
        id: well
        mod: root
        hovered: area.containsMouse
        pressed: area.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || root.density === "icon" ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon {
                width: 13; height: 13
                name: "camera"
                color: area.containsMouse || root.activeFocus ? Theme.text : Theme.textSecondary
            }
            BarLabel {
                visible: root.density !== "icon"
                text: root.word("Shot")
                baseColor: area.containsMouse || root.activeFocus ? Theme.text : Theme.textSecondary
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
                strong: true
            }
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right / middle
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => root.shot(e.button === Qt.RightButton ? "screen" : e.button === Qt.MiddleButton ? "window" : "region")
    }
}
