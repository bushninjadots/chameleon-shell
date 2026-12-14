pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs.services
import "../inkfx"

// ClockOrbWidget — Arrival Monolith desktop clock widget with static InkOrb C-ring and zero idle timers.
Item {
    id: root
    property bool active: true
    readonly property var batt: UPower.displayDevice
    readonly property int battPct: root.batt && root.batt.isPresent
        ? Math.round((root.batt.percentage > 1 ? root.batt.percentage / 100 : root.batt.percentage) * 100) : -1
    readonly property bool charging: !!root.batt && root.batt.state === UPowerDeviceState.Charging
    readonly property string timeStr: Qt.formatDateTime(ChronoService.zoned(wClock.date), ShellState.layout.clockFormat || "hh:mm AP")
    readonly property string dateStr: Qt.formatDateTime(ChronoService.zoned(wClock.date), "ddd dd MMM").toUpperCase()
    readonly property real orbSize: Math.max(38, Math.min(64, root.height - 20))

    SystemClock { id: wClock; precision: SystemClock.Minutes; enabled: root.visible && root.active }

    RowLayout {
        anchors.fill: parent
        spacing: Math.max(8, Math.round(root.width * 0.04))

        Item {
            Layout.preferredWidth: root.orbSize
            Layout.preferredHeight: root.orbSize
            Layout.alignment: Qt.AlignVCenter
            InkOrb {
                cx: root.orbSize / 2
                cy: root.orbSize / 2
                orbR: root.orbSize * 0.38
                time: 2.0
                interactive: true
                visible: GraphicsInfo.api !== GraphicsInfo.Software
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.round(root.orbSize * 0.72)
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: Theme.prismPrimary
                visible: GraphicsInfo.api === GraphicsInfo.Software
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: root.timeStr
                color: Theme.text
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.sizeXl
                font.weight: Font.DemiBold
                font.features: Theme.fontFeatures
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                text: root.dateStr
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                font.features: Theme.fontFeatures
                elide: Text.ElideRight
            }
            Text {
                Layout.fillWidth: true
                visible: root.height >= 92
                text: (root.battPct >= 0 ? (root.charging ? "CHG " : "BAT ") + root.battPct + "%" : "AC")
                    + "  ·  " + ContextProfile.current.toUpperCase()
                color: Theme.muted
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXs
                font.features: Theme.fontFeatures
                elide: Text.ElideRight
            }
        }
    }
}
