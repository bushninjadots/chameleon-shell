import QtQuick
import qs.components
import qs.services

// RadioModule — Systemma FM on the bar: click opens the radio panel, right-click turns the radio on or off, the wheel
// changes station. While it plays it shows a green dot and the frequency.
Module {
    id: root
    readonly property bool playing: RadioService.on
    readonly property string words: root.playing ? qsTr("Radio, %1 on %2").arg(RadioService.st.name || RadioService.status).arg(RadioService.freq) : qsTr("Radio, off")
    function openPanel() { if (!Ui.editMode) Ui.radioOpen = !Ui.radioOpen }

    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: root.words
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()
    tip: Ui.radioOpen ? "" : root.words + (root.playing ? qsTr(" · right-click turns it off") : qsTr(" · right-click turns it on"))
    UsersDemand { service: RadioService; active: root.effectiveVisible && root.bar !== null }

    BarWell {
        id: well
        mod: root
        active: Ui.radioOpen
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        Grid {
            columns: root.vertical || !root.playing ? 1 : root.density !== "icon" ? 3 : 2
            rowSpacing: 3
            columnSpacing: 6
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            LineIcon { name: "radio"; width: 14; height: 14; color: Theme.text }
            Rectangle { visible: root.playing; width: 5; height: 5; radius: width / 2; color: Theme.nominal }
            BarLabel {
                visible: root.playing && root.density !== "icon"
                text: RadioService.freq
                baseColor: Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
            }
        }
    }
    MouseArea {
        id: mouse
        property real carry: 0
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: e => { if (e.button === Qt.RightButton) RadioService.toggle(); else root.openPanel() }
        onWheel: e => {
            if (!root.playing) { e.accepted = false; return }
            carry += e.angleDelta.y / 120
            if (Math.abs(carry) >= 1) { RadioService.step(carry > 0 ? 1 : -1); carry = 0 }
        }
    }
}
