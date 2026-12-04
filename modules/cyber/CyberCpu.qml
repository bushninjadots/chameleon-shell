import QtQuick
import qs.services
import "CyberMath.js" as CM

// CyberCpu — CPU LED column (sandbox .cb-cpu): 12 rising bars, lit by load, the top three in the second accent when hot.
Row {
    id: cpu
    property real load: SystemStats.cpu        // 0..1 (SystemStats.users held by the rail)
    readonly property int lit: Math.round(Math.max(0, Math.min(1, load)) * 12)
    readonly property color kInk: CM.mix(Theme.signal, Theme.muted, 0.3)
    spacing: 7

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "CPU"
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.letterSpacing: 1.4
        color: cpu.kInk
    }
    Item {
        width: 12 * 3 + 11 * 2; height: 16
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: 12
            Rectangle {
                required property int index
                readonly property bool on: index < cpu.lit
                readonly property bool hot: on && index >= 9
                x: index * 5
                width: 3
                height: 16 * (0.4 + (index < 10 ? index * 0.05 : index === 10 ? 0.52 : 0.6))
                y: 16 - height
                color: hot ? Theme.nominal : on ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.1)
                Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
            }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        text: CM.pad2(Math.round(cpu.load * 100))
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd
        color: Theme.text
    }
}
