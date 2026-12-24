import QtQuick
import qs.services
import qs.components
import qs.modules.bar
import "../essentials/ColorMath.js" as CM

// ColorPickModule — 1-click eyedropper bar chip; left-click picks screen pixel, right-click opens swatch history.
Module {
    id: root

    readonly property var parsed: CM.parseHex(ColorPickService.activeHex)

    visible: true
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Screen Color Picker. Activate to sample a color")
    Accessible.onPressAction: ColorPickService.pick()
    Keys.onSpacePressed: ColorPickService.pick()
    Keys.onReturnPressed: ColorPickService.pick()

    tip: qsTr("Pick a colour from the screen") + (root.parsed ? qsTr(" · last: %1").arg(ColorPickService.activeHex) : "") + qsTr(" · right-click for past colours")

    BarWell {
        id: well
        mod: root
        active: Ui.colorPickerOpen || ColorPickService.picking
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || root.parsed === null || root.density === "icon" ? 1 : 2
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            LineIcon {
                name: "eyedropper"
                width: 12; height: 12
                color: ColorPickService.picking ? Theme.signal : Theme.textSecondary
            }
            Rectangle {
                visible: root.parsed !== null && root.density !== "icon"
                width: 9; height: 9; radius: 4.5
                color: root.parsed ? Qt.rgba(root.parsed.r / 255.0, root.parsed.g / 255.0, root.parsed.b / 255.0, 1.0) : Theme.signal
                border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.35)
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !Ui.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => e.button === Qt.RightButton ? (Ui.colorPickerOpen = !Ui.colorPickerOpen) : ColorPickService.pick()
    }
}
