import QtQuick
import qs.services

// EqDial — one number of the picked point: its name, its value and a slider.
Item {
    id: dial
    required property var host
    property string text: ""
    property string says: ""
    property real value: 0                       // 0..1
    property bool able: true
    signal began()
    signal moved(real v)
    height: name.height + 28
    opacity: able ? 1 : 0.4
    Text {
        id: name
        text: dial.text
        color: dial.host.soft
        font { family: Theme.font; pixelSize: dial.host.tMeta }
    }
    Text {
        anchors { right: parent.right; baseline: name.baseline }
        text: dial.says
        color: dial.host.ink
        font { family: Theme.fontMono; pixelSize: dial.host.tMeta; features: { "tnum": 1 } }
    }
    MusicSlider {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        label: dial.text + ", " + dial.says
        readOnly: !dial.able
        ink: dial.host.ink
        fillColor: Qt.alpha(dial.host.ink, 0.5)
        step: 0.01
        value: dial.value
        onDraggingChanged: if (dragging) dial.began()
        onMoved: v => dial.moved(v)
    }
}
