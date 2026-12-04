import QtQuick
import Quickshell.Services.UPower
import qs.services
import "CyberMath.js" as CM

// CyberPwr — cell battery (sandbox .cb-bat): 5 cells, a wave runs through them while charging, the lit cells blink in
// the second accent under 20 %. Hidden by the rail when there is no battery.
Row {
    id: pwr
    property bool motion: true
    readonly property real pct: Math.max(0, BatteryWatch.pct)
    readonly property bool charging: BatteryWatch.present && BatteryWatch.device.state === UPowerDeviceState.Charging
    readonly property bool low: BatteryWatch.present && pct < 0.2 && !charging
    readonly property int litCells: Math.ceil(pct * 5 - 0.001)
    readonly property color kInk: CM.mix(Theme.signal, Theme.muted, 0.3)
    property real wave: 0                     // 0..1 charge sweep phase
    property bool blinkOn: true
    spacing: 7

    NumberAnimation on wave { running: pwr.motion && pwr.charging; from: 0; to: 1; duration: Theme.animMs(1400); loops: Animation.Infinite }
    Timer { interval: 500; repeat: true; running: pwr.motion && pwr.low; onTriggered: pwr.blinkOn = !pwr.blinkOn; onRunningChanged: if (!running) pwr.blinkOn = true }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "PWR"
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.letterSpacing: 1.4
        color: pwr.kInk
    }
    Item {
        width: 5 * 4 + 4 * 2 + 6; height: 15
        anchors.verticalCenter: parent.verticalCenter
        Rectangle {
            width: parent.width - 2; height: parent.height
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)
        }
        Rectangle { x: parent.width - 2; y: 4; width: 2; height: parent.height - 8; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45) }
        Repeater {
            model: 5
            Rectangle {
                required property int index
                readonly property bool on: index < pwr.litCells
                // charging: each cell flashes as the sweep passes it (sandbox cellCharge, 0.15 s apart)
                readonly property real flash: pwr.charging && pwr.motion ? Math.max(0, 1 - Math.abs(((pwr.wave - index * 0.107) % 1 + 1) % 1 - 0.4) * 4) : 0
                x: 3 + index * 6; y: 3
                width: 4; height: 9
                color: pwr.low && on ? (pwr.blinkOn ? Theme.warning : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.1))
                     : flash > 0 ? CM.mix(Theme.surface, Theme.signal, flash, 1)
                     : on ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.1)
            }
        }
    }
    Text {                                    // a low battery is a fault: warning + [!], never the healthy colour
        anchors.verticalCenter: parent.verticalCenter
        visible: pwr.low
        text: "[!]"
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.Bold
        color: Theme.warning
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: 22
        text: String(Math.round(pwr.pct * 100))
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd
        color: Theme.text
    }
}
