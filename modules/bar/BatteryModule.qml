import QtQuick
import QtQuick.Shapes
import Quickshell.Services.UPower
import qs.services
import qs.modules.island

// Battery cell + island popout trigger (modules/island/BatteryPopup): outlined cell whose fill tracks the charge.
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
    // said while charging and when full on mains; the bare % on battery
    readonly property string tag: root.charging ? root.word("Charging ", "CHG ") : root.onMains ? root.word("Plugged in ", "AC ") : ""
    readonly property int secsLeft: !present ? 0 : root.charging ? Number(BatteryWatch.device.timeToFull) || 0
                                                                 : Number(BatteryWatch.device.timeToEmpty) || 0
    readonly property bool open: popupHost.open
    readonly property bool liquid: !root.vertical && ShellState.barValue(root.barId, "liquidGauges") === true
    function span(s) {
        const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60)
        return h > 0 ? qsTr("%1 h %2 min").arg(h).arg(m) : qsTr("%1 min").arg(m)
    }
    function openPanel() { if (root.present) popupHost.toggle() }
    visible: root.present
    implicitWidth: root.present ? well.implicitWidth : 0
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.present && root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: (root.charging ? qsTr("Battery %1 %, charging").arg(root.percent)
                    : root.onMains ? qsTr("Battery %1 %, on mains power").arg(root.percent)
                    : root.low ? qsTr("Battery low, %1 %").arg(root.percent) : qsTr("Battery %1 %").arg(root.percent))
                     + (root.secsLeft > 60 ? (root.charging ? qsTr(", full in %1") : qsTr(", %1 left")).arg(root.span(root.secsLeft)) : "")
    Accessible.onPressAction: root.openPanel()
    Keys.onSpacePressed: root.openPanel()
    Keys.onReturnPressed: root.openPanel()

    tip: bar && bar.popouts ? "" : Accessible.name

    IslandPopupHost { id: popupHost; module: root; pageKey: "battery"; popup: Qt.resolvedUrl("../island/BatteryPopup.qml") }

    BarWell {
        id: well
        mod: root
        active: root.open
        fault: root.low
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus

        underlay: LiquidFill {   // geometry "liquidGauges": behind icon & text so meniscus never cuts across digits
            id: batLiq
            anchors.fill: parent
            shown: root.liquid && root.present
            level: root.pct
            tint: root.low ? Theme.warning : root.charging ? Theme.nominal : Theme.text
            radius: well.radius
            watch: root
        }

        Grid {
            columns: root.vertical ? 1 : (root.low ? 1 : 0) + 1 + (root.density !== "icon" ? 1 : 0)
            rowSpacing: 3
            columnSpacing: 4
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            BarLabel {
                visible: root.low
                text: "[!]"
                baseColor: Theme.warningInk
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
            }
            Item {
                width: 20; height: 11
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.55)
                        strokeWidth: 1.25
                        fillColor: "transparent"
                        startX: 0.75; startY: 0.75
                        PathLine { x: 17.25; y: 0.75 }
                        PathLine { x: 17.25; y: 10.25 }
                        PathLine { x: 0.75; y: 10.25 }
                        PathLine { x: 0.75; y: 0.75 }
                    }
                }
                Rectangle { x: 18.5; y: 3.5; width: 1.5; height: 4; color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.55) }
                Rectangle {
                    x: 2.5; y: 2.5; width: 13; height: 6
                    color: root.tint
                    transform: Scale {
                        origin.x: 0
                        xScale: Math.max(0.08, root.pct)
                        Behavior on xScale { NumberAnimation { duration: Theme.animPanel; easing.type: Easing.OutCubic } }
                    }
                }
            }
            BarLabel {
                visible: root.density !== "icon"
                text: (root.vertical ? "" : root.tag) + qsTr("%1%").arg(root.percent)
                    + (!root.vertical && root.density === "full" && root.secsLeft > 60 && !root.onMains ? " · " + root.span(root.secsLeft) : "")
                baseColor: root.low ? Theme.warningInk : Theme.text
                font.pixelSize: root.vertical ? Theme.sizeXs : Theme.sizeSm
            }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onContainsMouseChanged: if (containsMouse) batLiq.kick(0.35)
        cursorShape: Qt.PointingHandCursor
        enabled: !Ui.editMode
        onClicked: root.openPanel()
    }
}
