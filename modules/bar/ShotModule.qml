import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// ShotModule — screenshot trigger. Left-click: drag a region; right-click: the whole focused screen;
// middle-click: the focused window. The capture toast follows (OPEN · COPY PATH · EDIT · LENS).
Module {
    id: root
    implicitWidth: row.implicitWidth

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        LineIcon {
            anchors.verticalCenter: parent.verticalCenter
            width: 11; height: 11
            name: "region"
            color: area.containsMouse ? Theme.text : Theme.textSecondary
        }
        BarLabel {
            visible: root.density !== "icon"
            anchors.verticalCenter: parent.verticalCenter
            text: "SHOT"
            baseColor: area.containsMouse ? Theme.text : Theme.textSecondary
            font.pixelSize: Theme.sizeSm
            strong: true
        }
    }

    // plain MouseArea: PanelAction fires `activated` for every button, these split left / right / middle
    MouseArea {
        id: area
        anchors.fill: parent
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Screenshot: click region, right-click screen, middle-click window")
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => CaptureService.shot(e.button === Qt.RightButton ? "screen" : e.button === Qt.MiddleButton ? "window" : "region", 120)
    }
}
