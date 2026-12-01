pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components

Item {
    id: detail
    required property var bar
    readonly property string style: bar.cfg.conceptStyle || ""
    visible: !bar.isBottom && bar.shape === "notch" && (style === "clean" || style === "telemetry")
    // the SYSTEM readout's thermal fault needs cpuTemp sampling while the telemetry row is up
    UsersDemand { service: SystemStats; active: detail.visible && detail.style === "telemetry" && detail.width >= 700 }

    Rectangle {
        visible: detail.style === "clean" && (detail.bar.cfg.left || []).length === 0
        x: 14; y: Math.round((detail.bar.barH - height) / 2)
        width: 14; height: 2; radius: 1
        color: launchHover.hovered ? Theme.signal : Theme.textSecondary
        Item {
            anchors.centerIn: parent; width: 32; height: detail.bar.barH
            Accessible.role: Accessible.Button
            Accessible.name: "Open launcher"
            Accessible.onPressAction: if (!Ui.editMode) Ui.launcherOpen = !Ui.launcherOpen
            HoverHandler { id: launchHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: !Ui.editMode; onTapped: Ui.launcherOpen = !Ui.launcherOpen }
        }
    }

    Shape {
        visible: detail.style === "telemetry" && detail.bar.notchDepth > 0 && detail.bar.notchList[0]?.pos === 0.5 && !(detail.bar.notchList[0]?.curve)
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.textSecondary
            strokeWidth: 3
            PathSvg {
                path: {
                    const bay = detail.bar.notchList[0]
                    if (!bay || !bay.depth) return ""
                    const left = (detail.width - bay.width) / 2
                    const right = (detail.width + bay.width) / 2
                    const y = detail.bar.barH - 1.5
                    const shoulder = bay.slope || bay.depth
                    return "M " + left + " " + y + " L " + (left + shoulder) + " " + (y + bay.depth)
                        + " H " + (right - shoulder) + " L " + right + " " + y
                }
            }
        }
    }

    Row {
        visible: detail.style === "telemetry" && detail.width >= 700 && (detail.bar.cfg.center || []).length <= 2
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: (detail.bar.baseNotches[0]?.width || 136) + 16
        Repeater {
            model: ["system", "network"]
            Item {
                id: readout
                required property string modelData
                readonly property bool network: modelData === "network"
                readonly property bool fault: network ? !NetworkService.connected : SystemStats.cpuTemp >= 85
                readonly property color ink: fault ? Theme.warning : network ? Theme.nominal : Theme.signal
                width: 122; height: detail.bar.barH
                Accessible.role: Accessible.Button
                Accessible.name: network ? "Open network controls" : "Open system telemetry"
                Accessible.onPressAction: openPanel()
                function openPanel() {
                    if (Ui.editMode) return
                    if (network) { detail.bar.bentoAnchorX = readout.mapToItem(null, readout.width / 2, 0).x; detail.bar.toggleBento("wifi") }
                    else detail.bar.drawerOpen = !detail.bar.drawerOpen
                }
                Rectangle { x: 0; y: 4; width: parent.width; height: 2; color: readout.ink }
                HazardBar {
                    x: 0; y: parent.height - 4; width: 36; height: 3
                    variant: readout.fault ? "warning" : "signal"
                    intensity: 0.55
                }
                BarLabel {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 1
                    text: readout.network ? (NetworkService.connected ? "NET // CONNECTED" : "[!] NET OFFLINE") : (readout.fault ? "[!] THERMAL" : "SYS.STATUS // OK")
                    baseColor: readout.network || readout.fault ? readout.ink : Theme.text
                    font.pixelSize: Theme.sizeXs
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: !Ui.editMode; onTapped: readout.openPanel() }
            }
        }
    }
}
