pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components
import qs.modules.bento

// BatteryBody — shared body for the Battery island popout (BarPopoutStage & standalone BatteryPopup).
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool cockpit: false
    property real panelW: 320

    readonly property var device: BatteryWatch.device
    readonly property var healthDevice: device && device.healthSupported ? device
        : (UPower.devices.values || []).find(item => item.isLaptopBattery && item.isPresent && item.healthSupported) || null
    readonly property bool present: BatteryWatch.present
    readonly property real pct: Math.max(0, Math.min(1, BatteryWatch.pct))
    readonly property int percent: Math.round(root.pct * 100)
    readonly property bool charging: present && device.state === UPowerDeviceState.Charging
    readonly property bool discharging: present && BatteryWatch.discharging
    readonly property bool onMains: present && !discharging && !charging
    readonly property bool low: discharging && root.pct < 0.2
    readonly property int secsLeft: !present ? 0 : charging ? (Number(device.timeToFull) || 0) : (Number(device.timeToEmpty) || 0)
    readonly property real powerW: present ? Math.abs(Number(device.changeRate) || 0) : 0
    readonly property real energyWh: present ? Math.max(0, Number(device.energy) || 0) : 0
    readonly property real capacityWh: present ? Math.max(0, Number(device.energyCapacity) || 0) : 0
    readonly property real healthPct: healthDevice ? Math.max(0, Number(healthDevice.healthPercentage) || 0) : 0
    readonly property color barTint: root.low ? Theme.warning : root.charging ? Theme.nominal : Theme.textSecondary

    readonly property string title: qsTr("BATTERY")
    readonly property string meta: !present ? qsTr("NO BATTERY")
        : charging ? qsTr("CHARGING")
        : onMains ? qsTr("ON MAINS")
        : low ? "[!] " + qsTr("LOW")
        : qsTr("ON BATTERY")
    readonly property color metaColor: root.low ? Theme.warning : root.charging ? Theme.nominal : Theme.textSecondary

    spacing: 8

    function span(seconds) {
        const mins = Math.max(1, Math.round(seconds / 60))
        const h = Math.floor(mins / 60), m = mins % 60
        return h > 0 ? qsTr("%1 h %2 min").arg(h).arg(m) : qsTr("%1 min").arg(m)
    }

    onActiveChanged: if (active) BentoPowerService.refresh()
    Component.onCompleted: BentoPowerService.refresh()

    // Hero charge readout + GPU-composited bar
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: heroCol.implicitHeight + 16
        radius: Theme.corner(6)
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.54)
        border.width: 1
        border.color: root.low ? Theme.warning : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)

        ColumnLayout {
            id: heroCol
            spacing: 6
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                BentoLabel {
                    text: root.present ? (root.percent + "%") : "--"
                    color: root.low ? Theme.warning : Theme.text
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.sizeXl
                }
                Item { Layout.fillWidth: true }
                BentoLabel {
                    text: !root.present ? qsTr("No system battery detected")
                        : root.secsLeft > 60 ? (root.charging ? qsTr("%1 until full") : qsTr("%1 remaining")).arg(root.span(root.secsLeft))
                        : root.onMains ? (root.percent >= 98 ? qsTr("Fully charged on AC") : qsTr("Plugged in · held at %1%").arg(root.percent))   // a charge limit (UPower: pending charge)
                        : UPowerDeviceState.toString(root.device.state)
                    color: Theme.textSecondary
                    font.pixelSize: Theme.sizeSm
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Theme.base
                border.width: 1
                border.color: Theme.hairline
                Rectangle {
                    x: 1; y: 1
                    width: Math.max(0, parent.width - 2)
                    height: parent.height - 2
                    radius: 2
                    color: root.barTint
                    transform: Scale {
                        origin.x: 0
                        xScale: root.present ? Math.max(0.02, root.pct) : 0.02
                        Behavior on xScale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    // 2x2 live telemetry tiles
    GridLayout {
        visible: root.present
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 6
        rowSpacing: 6

        component MetricTile: Rectangle {
            id: metricTile
            property string label: ""
            property string value: "--"
            implicitHeight: 42
            radius: Theme.corner(6)
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.54)
            border.width: 1
            border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
            Layout.fillWidth: true
            Column {
                spacing: 2
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
                BentoLabel { text: metricTile.label; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                BentoLabel { text: metricTile.value; color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd }
            }
        }

        MetricTile {
            label: qsTr("POWER DRAW")
            value: root.powerW > 0.05 ? root.powerW.toFixed(1) + " W" : "0.0 W"
        }
        MetricTile {
            label: qsTr("HEALTH")
            value: root.healthPct > 0 ? Math.round(root.healthPct) + "%" : "--"
        }
        MetricTile {
            label: qsTr("CAPACITY")
            value: root.capacityWh > 0 ? root.energyWh.toFixed(1) + " / " + root.capacityWh.toFixed(1) + " Wh" : "--"
        }
        MetricTile {
            label: qsTr("STATE")
            value: root.present ? UPowerDeviceState.toString(root.device.state) : "--"
        }
    }

    // Power profile selector
    BentoLabel { text: qsTr("POWER PROFILE"); color: Theme.textSecondary; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
    BentoLabel {
        visible: BentoPowerService.profiles.length === 0
        text: BentoPowerService.busy ? qsTr("Checking profiles…") : qsTr("Power profiles unavailable")
        color: Theme.textSecondary
        Layout.fillWidth: true
    }
    RowLayout {
        visible: BentoPowerService.profiles.length > 0
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: BentoPowerService.profiles
            Rectangle {
                id: profBtn
                required property string modelData
                readonly property bool selected: BentoPowerService.current === modelData
                Layout.fillWidth: true
                implicitHeight: 26
                radius: Theme.corner(4)
                color: selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                     : (profAction.containsMouse || profAction.activeFocus) ? Theme.elevated : Theme.surface
                border.width: 1
                border.color: selected || profAction.activeFocus ? Theme.signal : Theme.hairline
                Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
                BentoLabel {
                    anchors.centerIn: parent
                    text: BentoPowerService.label(profBtn.modelData)
                    color: profBtn.selected ? Theme.signal : Theme.text
                    font.pixelSize: Theme.sizeSm
                }
                PanelAction {
                    id: profAction
                    anchors.fill: parent
                    label: BentoPowerService.label(profBtn.modelData)
                    enabled: !BentoPowerService.busy   // the current one stays reachable so Tab and screen readers find it
                    hoverEnabled: true
                    Accessible.checkable: true
                    Accessible.checked: profBtn.selected
                    onActivated: if (!profBtn.selected) BentoPowerService.select(profBtn.modelData)
                }
            }
        }
    }
    BentoFault { message: BentoPowerService.error }
}
