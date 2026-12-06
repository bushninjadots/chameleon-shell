import QtQuick
import QtQuick.Shapes
import Quickshell.Services.UPower
import qs.services

// Battery cell (ported from the pen.dev shell sandbox bar): outlined cell whose fill tracks the charge.
// Charging = nominal; under 20 % while discharging = warning with the [!] prefix. Hidden on machines without a battery.
// Event driven through UPower (BatteryWatch.device); no polling.
Module {
    id: root
    readonly property bool present: BatteryWatch.present
    readonly property real pct: Math.max(0, BatteryWatch.pct)
    readonly property bool charging: present && BatteryWatch.device.state === UPowerDeviceState.Charging
    readonly property bool low: present && BatteryWatch.discharging && pct < 0.2
    readonly property color tint: root.low ? Theme.warning : root.charging ? Theme.nominal : Theme.textSecondary
    readonly property int percent: Math.round(root.pct * 100)
    readonly property bool onMains: present && !BatteryWatch.discharging && !charging
    // The bar's tag style (UPD 0, MUTE): CHG while charging, AC when full on mains, the bare % on battery.
    readonly property string tag: root.charging ? "CHG " : root.onMains ? "AC " : ""
    readonly property int secsLeft: !present ? 0 : root.charging ? Number(BatteryWatch.device.timeToFull) || 0
                                                                 : Number(BatteryWatch.device.timeToEmpty) || 0
    function span(s) {
        const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60)
        return h > 0 ? qsTr("%1 h %2 min").arg(h).arg(m) : qsTr("%1 min").arg(m)
    }
    visible: root.present
    implicitWidth: root.present ? well.implicitWidth : 0
    implicitHeight: well.implicitHeight
    Accessible.role: Accessible.StaticText
    Accessible.name: (root.charging ? qsTr("Battery %1 %, charging").arg(root.percent)
                    : root.onMains ? qsTr("Battery %1 %, on mains power").arg(root.percent)
                    : root.low ? qsTr("Battery low, %1 %").arg(root.percent) : qsTr("Battery %1 %").arg(root.percent))
                     + (root.secsLeft > 60 ? (root.charging ? qsTr(", full in %1") : qsTr(", %1 left")).arg(root.span(root.secsLeft)) : "")

    BarWell {
        id: well
        mod: root
        fault: root.low

        Row {
            spacing: 5
            BarLabel {
                visible: root.low
                text: "[!]"
                baseColor: Theme.warning
                font.pixelSize: Theme.sizeSm
                anchors.verticalCenter: parent.verticalCenter
            }
            Item {
                width: 20; height: 11
                anchors.verticalCenter: parent.verticalCenter
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: root.tint
                        strokeWidth: 1.25
                        fillColor: "transparent"
                        startX: 0.75; startY: 0.75
                        PathLine { x: 17.25; y: 0.75 }
                        PathLine { x: 17.25; y: 10.25 }
                        PathLine { x: 0.75; y: 10.25 }
                        PathLine { x: 0.75; y: 0.75 }
                    }
                }
                Rectangle { x: 18.5; y: 3.5; width: 1.5; height: 4; color: root.tint }
                Rectangle {
                    x: 2.5; y: 2.5; height: 6
                    width: Math.max(1, 13 * root.pct)
                    color: root.tint
                    Behavior on width { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
                }
            }
            BarLabel {
                visible: !root.vertical && root.density !== "icon"
                text: root.tag + qsTr("%1%").arg(root.percent)
                    + (root.density === "full" && root.secsLeft > 60 && !root.onMains ? " · " + root.span(root.secsLeft) : "")
                baseColor: root.low ? Theme.warning : Theme.text
                font.pixelSize: Theme.sizeSm
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
