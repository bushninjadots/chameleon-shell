import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.island

// RadioKeys — the radio's buttons: the station before and after, on and off, the telephone.
RowLayout {
    id: keys
    readonly property bool on: RadioService.on
    readonly property bool calling: Boolean(RadioService.st.phone)
    spacing: 6
    IslandButton { implicitWidth: 34; implicitHeight: 34; label: qsTr("Previous station"); onActivated: RadioService.step(-1); LineIcon { anchors.centerIn: parent; width: 13; height: 13; name: "prev"; color: Theme.text } }
    Rectangle {
        id: main
        Layout.fillWidth: true
        implicitHeight: 34
        radius: Theme.corner(6)
        color: keys.on ? (mainAct.containsMouse ? Theme.surface : Theme.base) : mainAct.containsMouse ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.88)
        border.width: 1
        border.color: keys.on ? Theme.nominal : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.animMs(140) } }
        Row {
            anchors.centerIn: parent
            spacing: 8
            LineIcon { anchors.verticalCenter: parent.verticalCenter; width: 13; height: 13; name: "power"; color: word.color }
            BentoLabel { id: word; text: keys.on ? qsTr("TURN OFF") : qsTr("TURN ON"); font.pixelSize: Theme.sizeMd; color: keys.on ? Theme.text : Theme.base }
        }
        PanelAction { id: mainAct; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: word.text; onActivated: RadioService.toggle() }
    }
    IslandButton { implicitWidth: 34; implicitHeight: 34; label: qsTr("Next station"); onActivated: RadioService.step(1); LineIcon { anchors.centerIn: parent; width: 13; height: 13; name: "next"; color: Theme.text } }
    IslandButton {
        id: call
        Layout.preferredWidth: 116
        implicitHeight: 34
        selected: keys.calling
        label: keys.calling ? qsTr("Hang up") : qsTr("Phone in")
        onActivated: RadioService.send({ do: keys.calling ? "hang" : "call" })
        Row {
            anchors.centerIn: parent
            spacing: 8
            LineIcon { anchors.verticalCenter: parent.verticalCenter; width: 13; height: 13; name: keys.calling ? "close" : "mic"; color: say.color }
            BentoLabel { id: say; text: keys.calling ? qsTr("HANG UP") : qsTr("PHONE IN"); font.pixelSize: Theme.sizeMd; color: keys.calling ? Theme.signal : Theme.text }
        }
    }
}
