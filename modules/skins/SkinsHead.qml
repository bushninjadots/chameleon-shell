import QtQuick
import qs.services
import qs.components

// SkinsHead — the line above the desktop: what this is, which parts to take from a skin, what was just done, and the ways out.
Item {
    id: root
    required property var view               // SkinsView
    readonly property var ink: root.view.ink
    implicitHeight: 56 + (root.tight ? 36 : 0)
    height: implicitHeight
    readonly property bool tight: title.width + parts.width + outs.width + 128 > root.width      // too narrow: the parts get their own line

    ChamLabel {
        id: title
        x: 32; y: (56 - height) / 2
        text: qsTr("Skins")
        font.pixelSize: Theme.sizeXl; font.letterSpacing: 0
        color: root.ink.text
    }
    Row {
        id: parts
        x: root.tight ? 24 : title.x + title.width + 32; y: root.tight ? 52 : (56 - height) / 2
        spacing: 4
        ChamLabel { anchors.verticalCenter: parent.verticalCenter; text: qsTr("Take from a skin:"); rightPadding: 4; font.pixelSize: Theme.sizeLg; font.letterSpacing: 0; font.weight: Font.Normal; color: root.ink.muted }
        SkinButton { ink: root.ink; toggle: true; on: root.view.takeWall; text: qsTr("Wallpaper and colours"); key: "1"; onClicked: root.view.part("wall") }
        SkinButton { ink: root.ink; toggle: true; on: root.view.takeBars; text: qsTr("Bars and widgets"); key: "2"; onClicked: root.view.part("bars") }
    }
    Row {
        id: outs
        anchors.right: parent.right; anchors.rightMargin: 24
        y: (56 - height) / 2
        spacing: 4
        SkinButton { ink: root.ink; bare: true; visible: SkinsService.before !== null; text: qsTr("Go back"); key: "Backspace"; onClicked: root.view.back() }
        SkinButton { ink: root.ink; bare: true; text: qsTr("Close"); key: "Esc"; onClicked: root.view.leave() }
    }
    // what was just done, with its undo
    Rectangle {
        readonly property bool on: root.view.told !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.implicitHeight + 16
        z: 2
        width: said.implicitWidth + 24; height: said.implicitHeight + 12
        radius: Theme.corner(8)
        color: root.ink.surface; border.width: 1; border.color: Qt.rgba(root.ink.text.r, root.ink.text.g, root.ink.text.b, 0.2)
        opacity: on ? 1 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(160) } }
        Accessible.role: Accessible.AlertMessage; Accessible.name: root.view.told
        Row {
            id: said
            anchors.centerIn: parent
            spacing: 12
            ChamLabel { property string last: ""; readonly property string now: root.view.told; onNowChanged: if (now) last = now; anchors.verticalCenter: parent.verticalCenter; text: last; font.pixelSize: Theme.sizeLg; font.letterSpacing: 0; font.weight: Font.Normal; color: root.ink.text }
            SkinButton { ink: root.ink; bare: true; visible: root.view.undo !== null; text: qsTr("Undo"); key: "Z"; onClicked: { const f = root.view.undo; root.view.undo = null; root.view.told = ""; if (f) f() } }
        }
    }
}
