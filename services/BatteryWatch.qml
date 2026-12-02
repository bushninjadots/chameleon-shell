pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "power/BatteryAlert.js" as Alert

// BatteryWatch — one notification at 20 % and a critical one at 10 % while discharging; plugging in re-arms them.
// Event driven (UPower signals), no polling. Started from shell.qml.
Singleton {
    id: root
    readonly property var device: UPower.displayDevice
    readonly property bool present: !!device && device.isPresent
    readonly property real pct: present ? (device.percentage > 1 ? device.percentage / 100 : device.percentage) : -1
    readonly property bool discharging: present && device.state === UPowerDeviceState.Discharging
    property int sent: 100

    function check() {
        const r = Alert.next(root.pct, root.discharging, root.sent)
        root.sent = r.sent
        if (r.fire === 20)
            Quickshell.execDetached(["notify-send", "-a", "Chameleon", "-i", "battery-low", qsTr("Battery low"), qsTr("%1 % left — plug in soon").arg(Math.round(root.pct * 100))])
        else if (r.fire === 10)
            Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Chameleon", "-i", "battery-caution", "[!] " + qsTr("Battery critical"), qsTr("%1 % left — plug in now").arg(Math.round(root.pct * 100))])
    }
    onPctChanged: check()
    onDischargingChanged: check()
}
