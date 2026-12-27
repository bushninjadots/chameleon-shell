import QtQuick
import QtQuick.Layouts
import qs.services

// InkformBackdropToggle — DIM / CLEAR in the Inkform launcher's header: a dimmed screen behind it, or nothing at all
// (layout.launcherBackdrop, also in Settings).
RowLayout {
    id: root
    required property var stage             // InkformStage
    spacing: 10
    Rectangle {
        Layout.preferredWidth: 1; Layout.preferredHeight: 16
        color: Theme.hairline
    }
    Item {
        id: bgToggle
        Layout.preferredWidth: bgLbl.implicitWidth + 14; Layout.preferredHeight: 20
        Rectangle {
            anchors.fill: parent; radius: Theme.corner(4)
            color: bgHit.containsMouse ? root.stage.wash : "transparent"
        }
        Text {
            id: bgLbl
            anchors.centerIn: parent
            text: root.stage.backdropOn ? qsTr("DIM") : qsTr("CLEAR")
            color: !root.stage.backdropOn ? root.stage.accentTint : (bgHit.containsMouse ? root.stage.ink : root.stage.fgSub)
            font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 0.6
        }
        MouseArea {
            id: bgHit
            anchors { fill: parent; topMargin: -2; bottomMargin: -2 }
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Button
            Accessible.name: root.stage.backdropOn ? qsTr("Background dimmed — switch to clear") : qsTr("Background clear — switch to dimmed")
            onClicked: ShellState.set("layout", "launcherBackdrop", root.stage.backdropOn ? "transparent" : "backdrop")
        }
    }
}
