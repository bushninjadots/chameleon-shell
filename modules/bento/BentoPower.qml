pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.components
import qs.services

ColumnLayout {
    id: battery
    readonly property var device: UPower.displayDevice
    readonly property var healthDevice: device?.healthSupported ? device
        : UPower.devices.values.find(item => item.isLaptopBattery && item.isPresent && item.healthSupported)
    readonly property bool present: !!device?.isPresent
    readonly property bool charging: device?.state === UPowerDeviceState.Charging
    readonly property bool discharging: device?.state === UPowerDeviceState.Discharging
    readonly property real remaining: charging ? device.timeToFull : discharging ? device.timeToEmpty : 0

    function percent(value) { return Math.round(value > 1 ? value : value * 100) + "%" }
    function duration(seconds) {
        const minutes = Math.max(1, Math.round(seconds / 60))
        return minutes < 60 ? qsTr("%1 min").arg(minutes)
            : qsTr("%1 h %2 min").arg(Math.floor(minutes / 60)).arg(minutes % 60)
    }

    Component.onCompleted: BentoPowerService.refresh()

    BentoLabel {
        Layout.fillWidth: true
        text: !battery.present ? qsTr("No system battery")
            : qsTr("%1 · %2").arg(battery.percent(battery.device.percentage))
                .arg(UPowerDeviceState.toString(battery.device.state))
        font.pixelSize: Theme.sizeLg
    }
    BentoLabel {
        visible: battery.present && battery.remaining > 0
        text: (battery.charging ? qsTr("%1 until full") : qsTr("%1 remaining")).arg(battery.duration(battery.remaining))
        Layout.fillWidth: true
    }
    BentoLabel {
        visible: battery.present && !!battery.healthDevice
        text: qsTr("Battery health %1").arg(battery.percent(battery.healthDevice?.healthPercentage ?? 0))
        Layout.fillWidth: true
    }

    BentoLabel { text: qsTr("POWER PROFILE"); font.pixelSize: Theme.sizeMd; Layout.fillWidth: true }
    BentoLabel {
        visible: BentoPowerService.profiles.length === 0
        text: BentoPowerService.busy ? qsTr("Checking profiles…") : qsTr("Power profiles unavailable")
        color: Theme.textSecondary
        Layout.fillWidth: true
    }
    Repeater {
        model: BentoPowerService.profiles
        Rectangle {
            id: row
            required property string modelData
            readonly property bool selected: BentoPowerService.current === modelData
            Layout.fillWidth: true
            implicitHeight: 26
            color: selected || action.containsMouse ? Theme.surface : Theme.base
            border.width: 1
            border.color: selected ? Theme.nominal : Theme.hairline
            BentoLabel {
                anchors.fill: parent
                anchors.leftMargin: 7
                verticalAlignment: Text.AlignVCenter
                text: BentoPowerService.label(row.modelData) + (row.selected ? qsTr(" · Active") : "")
                font.pixelSize: Theme.sizeMd
            }
            PanelAction {
                id: action
                anchors.fill: parent
                label: BentoPowerService.label(row.modelData)
                enabled: !BentoPowerService.busy && !row.selected
                hoverEnabled: true
                onActivated: BentoPowerService.select(row.modelData)
            }
        }
    }
    BentoFault { message: BentoPowerService.error }
}
