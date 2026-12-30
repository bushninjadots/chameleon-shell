import QtQuick
import qs.services
import qs.components

// EqChip — one word to press under the equaliser. `on`: it is the one in use, or it is switched on. `held` follows a press
// that lasts (Hold for the original).
Item {
    id: chip
    required property var host
    property string text: ""
    property string label: text
    property bool on: false
    property bool checkable: false
    property bool able: true
    property bool holding: false
    signal clicked()
    signal held(bool down)
    width: word.implicitWidth + 24
    height: Math.max(28, Math.round(38 * host.k))
    opacity: able ? 1 : 0.4
    activeFocusOnTab: able
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.checkable: checkable
    Accessible.checked: on
    Accessible.onPressAction: if (chip.able) chip.clicked()
    Keys.onPressed: e => {
        if (e.key !== Qt.Key_Space && e.key !== Qt.Key_Return && e.key !== Qt.Key_Enter) return
        if (!e.isAutoRepeat && chip.able) { if (chip.holding) chip.held(true); else chip.clicked() }
        e.accepted = true
    }
    Keys.onReleased: e => { if (chip.holding && !e.isAutoRepeat && (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { chip.held(false); e.accepted = true } }
    onActiveFocusChanged: if (!activeFocus && holding) held(false)

    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(6)
        color: chip.on ? Qt.alpha(chip.host.ink, 0.14) : area.containsMouse && chip.able ? Qt.alpha(chip.host.ink, 0.07) : Qt.alpha(chip.host.sheet, 0.6)
        border.width: 1
        border.color: chip.on ? Qt.alpha(chip.host.ink, 0.5) : Theme.outlineOf(chip.host.ink, 0.12)
    }
    Text {
        id: word
        anchors.centerIn: parent
        text: chip.text
        color: chip.on || area.containsMouse ? chip.host.ink : chip.host.soft
        font { family: Theme.font; pixelSize: chip.host.tMeta }
    }
    FocusRing { shown: chip.activeFocus; controlRadius: Theme.corner(6) }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: chip.able
        cursorShape: Qt.PointingHandCursor
        onPressed: if (chip.holding) chip.held(true)
        onReleased: if (chip.holding) chip.held(false)
        onCanceled: if (chip.holding) chip.held(false)
        onClicked: if (!chip.holding) chip.clicked()
    }
}
