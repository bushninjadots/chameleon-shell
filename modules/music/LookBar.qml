import QtQuick
import qs.services
import qs.components

// LookBar — the player's lower left corner: which look it has, the equaliser, and how loud it is. It leaves with the buttons.
Rectangle {
    id: bar
    required property var host
    readonly property var names: ({ record: qsTr("Record"), water: qsTr("Water"), glass: qsTr("Glass") })
    width: row.width + 24
    height: Math.max(36, Math.round(44 * host.k))
    radius: Theme.corner(8)
    color: Qt.alpha(host.sheet, 0.78)
    border.width: 1
    border.color: Theme.outlineOf(host.ink, 0.12)

    Row {
        id: row
        x: 12
        height: parent.height
        spacing: 4
        Repeater {
            model: bar.host.plain ? [] : ["record", "water", "glass"]      // without a graphics card they are all the same
            Item {
                id: key
                required property string modelData
                readonly property bool on: bar.host.look === modelData
                width: word.implicitWidth + 16; height: bar.height
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: qsTr("%1 look (V for the next)").arg(bar.names[modelData])
                Accessible.checked: on
                Accessible.onPressAction: bar.host.setLook(modelData)
                Keys.onReturnPressed: bar.host.setLook(modelData)
                Keys.onSpacePressed: bar.host.setLook(modelData)
                Text {
                    id: word
                    anchors.centerIn: parent
                    text: bar.names[key.modelData]
                    color: key.on || area.containsMouse ? bar.host.ink : bar.host.soft
                    font { family: Theme.font; pixelSize: bar.host.tMeta }
                }
                Rectangle { anchors { horizontalCenter: parent.horizontalCenter; top: word.bottom; topMargin: 2 } width: word.width; height: 1; color: bar.host.ink; visible: key.on }
                FocusRing { shown: key.activeFocus; controlRadius: Theme.corner(4) }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bar.host.setLook(key.modelData) }
            }
        }
        Item { visible: !bar.host.plain; width: 8; height: 1 }
        Item {
            id: tuneKey
            width: tuneWord.implicitWidth + 16; height: bar.height
            activeFocusOnTab: true
            Accessible.role: Accessible.CheckBox
            Accessible.name: qsTr("Equaliser (E)")
            Accessible.checked: bar.host.eq
            Accessible.onPressAction: bar.host.toggleEq()
            Keys.onReturnPressed: bar.host.toggleEq()
            Keys.onSpacePressed: bar.host.toggleEq()
            Text {
                id: tuneWord
                anchors.centerIn: parent
                text: qsTr("Equaliser")
                color: bar.host.eq || tuneArea.containsMouse ? bar.host.ink : bar.host.soft
                font { family: Theme.font; pixelSize: bar.host.tMeta }
            }
            Rectangle { anchors { horizontalCenter: parent.horizontalCenter; top: tuneWord.bottom; topMargin: 2 } width: tuneWord.width; height: 1; color: bar.host.ink; visible: bar.host.eq }
            FocusRing { shown: tuneKey.activeFocus; controlRadius: Theme.corner(4) }
            MouseArea { id: tuneArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bar.host.toggleEq() }
        }
        MusicButton { host: bar.host; anchors.verticalCenter: parent.verticalCenter; size: Math.max(28, Math.round(36 * bar.host.k)); icon: bar.host.audio.muted ? "volMute" : "vol"; label: qsTr("Mute (M)"); checkable: true; on: bar.host.audio.muted; onColor: bar.host.soft; onClicked: bar.host.audio.toggleMute() }
        MusicSlider {
            anchors.verticalCenter: parent.verticalCenter
            width: 120 * bar.host.k
            label: qsTr("Volume, %1 percent").arg(Math.round(bar.host.audio.volume * 100))
            ink: bar.host.ink
            fillColor: bar.host.accent
            value: bar.host.audio.volume
            onMoved: v => { if (bar.host.audio.muted) bar.host.audio.toggleMute(); bar.host.audio.setVolume(v) }
        }
    }
    // presses between the parts are not for the picture behind
    MouseArea { anchors.fill: parent; z: -1; Accessible.ignored: true }
}
