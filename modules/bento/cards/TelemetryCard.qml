pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components
import qs.modules.bento
import "../BentoLogic.js" as BentoLogic

// TelemetryCard — fixed-width tabular CPU/MEM/TEMP/BAT readouts + single [!] HazardBar fault line.
ColumnLayout {
    id: root
    required property var panel

    readonly property var batt: UPower.displayDevice
    readonly property real battPct: root.batt && root.batt.isPresent
        ? (root.batt.percentage > 1 ? root.batt.percentage / 100 : root.batt.percentage) : -1
    readonly property bool charging: !!root.batt && root.batt.state === UPowerDeviceState.Charging
    readonly property bool fullBat: !!root.batt && root.batt.state === UPowerDeviceState.FullyCharged
    readonly property string faultText: BentoLogic.faultLine({
        connected: NetworkService.connected,
        lastError: "",
        cpuTemp: SystemStats.cpuTemp,
        battPct: root.battPct,
        charging: root.charging
    })

    spacing: 5

    function padPct(v) { return String(Math.round(Math.max(0, Math.min(1, v)) * 100)).padStart(3, " ") + "%" }

    GridLayout {
        columns: 2
        rowSpacing: 3
        columnSpacing: 8
        Layout.fillWidth: true

        BentoLabel { text: "CPU " + (SystemStats.cpuAvailable ? root.padPct(SystemStats.cpu) : "  —"); font.weight: Font.Medium; Layout.fillWidth: true }
        BentoLabel { text: "MEM " + (SystemStats.memTotalGiB > 0 ? root.padPct(SystemStats.mem) : "  —"); font.weight: Font.Medium; Layout.fillWidth: true }
        BentoLabel {
            text: "TMP " + (SystemStats.cpuTemp > 0 ? String(Math.round(SystemStats.cpuTemp)).padStart(3, " ") + "°C" : "  —")
            font.weight: Font.Medium
            Layout.fillWidth: true
        }
        BentoLabel {
            text: "BAT " + (root.battPct >= 0
                ? String(Math.round(root.battPct * 100)).padStart(3, " ") + "% " + (root.charging ? "CHG" : root.fullBat ? "FULL" : "DIS")
                : " AC") + " ›"
            font.weight: Font.Medium
            Layout.fillWidth: true
            PanelAction {
                id: batteryAction
                anchors.fill: parent
                label: qsTr("Battery and power profiles")
                onActivated: root.panel.openSubView("power", batteryAction)
            }
        }
    }

    RowLayout {
        visible: root.faultText.length > 0
        spacing: 6
        Layout.fillWidth: true
        HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
        BentoLabel { text: root.faultText; color: Theme.warning; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
    }
}
