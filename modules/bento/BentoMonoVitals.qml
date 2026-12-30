pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components
import qs.modules.bento
import "BentoLogic.js" as BentoLogic
import "../../services/stats/StatsParse.js" as P

// BentoMonoVitals — frameless VITALS lens for BentoMonolith: borderless editorial stat columns,
// Theme.prismPrimary area sparklines, per-core bars, dual NET readout, DISK bar, and TOP 3 processes.
ColumnLayout {
    id: root
    required property var slab
    required property var panel

    readonly property var batt: UPower.displayDevice
    readonly property real battPct: root.batt && root.batt.isPresent
        ? (root.batt.percentage > 1 ? root.batt.percentage / 100 : root.batt.percentage) : -1
    readonly property bool charging: !!root.batt && root.batt.state === UPowerDeviceState.Charging
    readonly property bool fullBat: !!root.batt && root.batt.state === UPowerDeviceState.FullyCharged
    readonly property bool hot: SystemStats.cpuTemp > 85
    readonly property bool diskFull: SystemStats.diskSize > 0 && SystemStats.diskUsed / SystemStats.diskSize > 0.92
    readonly property string faultText: BentoLogic.faultLine({
        connected: NetworkService.connected, lastError: NetworkService.lastError || "",
        cpuTemp: SystemStats.cpuTemp, battPct: root.battPct, charging: root.charging
    })

    spacing: 10

    function pct(v) { return v < 0 ? "—" : Math.round(Math.max(0, Math.min(1, v)) * 100) + "%" }

    readonly property bool vitalsLive: root.visible && root.panel.visible !== false
    property bool _counted: false
    function _count(on) {
        if (on === root._counted) return
        root._counted = on
        SystemStats.detailUsers = Math.max(0, SystemStats.detailUsers + (on ? 1 : -1))
    }
    onVitalsLiveChanged: root._count(root.vitalsLive)
    Component.onCompleted: root._count(root.vitalsLive)
    Component.onDestruction: root._count(false)
    NetDemand { rates: root.vitalsLive }

    component MonoStat: ColumnLayout {
        id: st
        property string title: ""
        property string value: ""
        property string sub: ""
        property var values: []
        property real max: 1
        property bool fault: false
        Layout.fillWidth: true
        spacing: 4
        Accessible.role: Accessible.StaticText
        Accessible.name: st.title + " " + st.value + " " + st.sub

        RowLayout {
            Layout.fillWidth: true
            BentoLabel { text: (st.fault ? "[!] " : "") + st.title; font.pixelSize: Theme.sizeRead; color: st.fault ? Theme.warning : Theme.muted }
            Item { Layout.fillWidth: true }
            BentoLabel { text: st.value; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold; color: st.fault ? Theme.warning : Theme.text }
        }
        BentoSpark {
            values: st.values; max: st.max; floor: 1
            color: st.fault ? Theme.warning : Theme.prismPrimary
            Layout.fillWidth: true; Layout.preferredHeight: 22
        }
        Rectangle {
            implicitHeight: 1; Layout.fillWidth: true; opacity: 0.45
            color: st.fault ? Theme.warning : Theme.hairline
        }
        BentoLabel {
            text: st.sub || " "
            font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.fillWidth: true
        }
    }

    // 4 frameless stat columns
    GridLayout {
        columns: 2; columnSpacing: 16; rowSpacing: 10; Layout.fillWidth: true
        MonoStat {
            title: "CPU"; value: SystemStats.cpuAvailable ? root.pct(SystemStats.cpu) : "—"
            sub: SystemStats.cpuMhz > 0 ? (SystemStats.cpuMhz / 1000).toFixed(2) + " GHz" : ""
            values: SystemStats.cpuHist
        }
        MonoStat {
            title: "Memory"; value: SystemStats.memTotalGiB > 0 ? root.pct(SystemStats.mem) : "—"
            sub: SystemStats.memTotalGiB > 0 ? SystemStats.memUsedGiB.toFixed(1) + " / " + SystemStats.memTotalGiB.toFixed(1) + " GiB" : ""
            values: SystemStats.memHist
        }
        MonoStat {
            title: "Temp"; value: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "—"
            sub: root.hot ? qsTr("Thermal throttling risk") : qsTr("Package sensor")
            values: SystemStats.tempHist; max: 100; fault: root.hot
        }
        MonoStat {
            title: "GPU"; value: root.pct(SystemStats.gpu)
            sub: SystemStats.gpu < 0 ? qsTr("Idle / No counter") : qsTr("Active render")
            values: SystemStats.gpuHist
        }
    }

    // Per-core ink bars + dual NET line
    RowLayout {
        Layout.fillWidth: true; spacing: 12
        ColumnLayout {
            visible: SystemStats.cores.length > 0
            Layout.fillWidth: true; spacing: 3
            BentoLabel { text: qsTr("Cores · %1 threads").arg(SystemStats.cores.length); font.pixelSize: Theme.sizeRead; color: Theme.muted }
            Row {
                id: coreRow
                Layout.fillWidth: true; Layout.preferredHeight: 16; spacing: 2
                readonly property real barW: Math.max(2, (width - spacing * (SystemStats.cores.length - 1)) / Math.max(1, SystemStats.cores.length))
                Repeater {
                    model: SystemStats.cores
                    Rectangle {
                        required property real modelData
                        width: coreRow.barW; height: 16
                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.07)
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: Math.max(1, parent.height * modelData)
                            color: Theme.signal; opacity: 0.4 + 0.6 * modelData
                        }
                    }
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: SystemStats.cores.length === 0
            Layout.preferredWidth: SystemStats.cores.length > 0 ? 148 : -1
            spacing: 3
            BentoLabel {
                text: "↓ " + P.rate(NetworkService.rxRate) + "  ↑ " + P.rate(NetworkService.txRate)
                font.pixelSize: Theme.sizeRead; color: Theme.textSecondary
            }
            Item {
                Layout.fillWidth: true; implicitHeight: 16
                readonly property real peak: Math.max(65536, ...SystemStats.rxHist, ...SystemStats.txHist)
                BentoSpark { anchors.fill: parent; values: SystemStats.rxHist; max: parent.peak; color: Theme.prismPrimary }
                BentoSpark { anchors.fill: parent; values: SystemStats.txHist; max: parent.peak; color: Theme.textSecondary }
            }
        }
    }

    Rectangle {
        implicitHeight: 1; Layout.fillWidth: true; opacity: 0.55
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.15; color: Theme.hairline }
            GradientStop { position: 0.85; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Hairline DISK / + Battery › + TOP 3 processes
    ColumnLayout {
        Layout.fillWidth: true; spacing: 4
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            BentoLabel { text: (root.diskFull ? "[!] " : "") + qsTr("Disk"); font.pixelSize: Theme.sizeRead; color: root.diskFull ? Theme.warning : Theme.muted }
            BentoLabel {
                text: SystemStats.diskSize > 0 ? P.gib(SystemStats.diskUsed) + " / " + P.gib(SystemStats.diskSize) + " GiB" : "—"
                font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.fillWidth: true
            }
            BentoLabel {
                text: (root.battPct < 0 ? "Plugged in" : Math.round(root.battPct * 100) + "% " + (root.charging ? "charging" : root.fullBat ? "full" : BatteryWatch.discharging ? "on battery" : "Plugged in")) + " ›"
                font.pixelSize: Theme.sizeRead
                color: battAct.containsMouse || battAct.activeFocus ? Theme.signal : Theme.textSecondary
                PanelAction {
                    id: battAct; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    label: qsTr("Battery and power profiles")
                    onActivated: root.panel.openSubView("power", battAct)
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true; implicitHeight: 2
            color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.35)
            Rectangle {
                width: parent.width * (SystemStats.diskSize > 0 ? Math.min(1, SystemStats.diskUsed / SystemStats.diskSize) : 0)
                height: parent.height; color: root.diskFull ? Theme.warning : Theme.signal
            }
        }
    }

    ColumnLayout {
        visible: SystemStats.topProcs.length > 0
        Layout.fillWidth: true; spacing: 3
        RowLayout {
            Layout.fillWidth: true
            BentoLabel { text: qsTr("Busiest programs"); font.pixelSize: Theme.sizeRead; color: Theme.muted; Layout.fillWidth: true }
            BentoLabel { text: "CPU"; font.pixelSize: Theme.sizeRead; color: Theme.muted; Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight }
            BentoLabel { text: "Memory"; font.pixelSize: Theme.sizeRead; color: Theme.muted; Layout.preferredWidth: 56; horizontalAlignment: Text.AlignRight }
        }
        Repeater {
            model: SystemStats.topProcs.slice(0, 3)
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                BentoLabel { text: modelData.name; font.pixelSize: Theme.sizeRead; color: Theme.text; Layout.fillWidth: true }
                BentoLabel { text: modelData.cpu.toFixed(1) + "%"; font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight }
                BentoLabel { text: modelData.mem.toFixed(1) + "%"; font.pixelSize: Theme.sizeRead; color: Theme.muted; Layout.preferredWidth: 56; horizontalAlignment: Text.AlignRight }
            }
        }
    }

    Item { Layout.fillHeight: true }
    BentoFault { message: root.faultText }
}
