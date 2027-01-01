pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.services
import qs.components
import qs.modules.bento
import "../BentoLogic.js" as BentoLogic
import "../../../services/stats/StatsParse.js" as P

// TelemetryCard — live system telemetry: CPU / memory / temperature / GPU tiles with 2-minute graphs, a bar per CPU
// thread, network up/down graph, root disk, battery (› power view) and the busiest processes. SystemStats only does
// the detailed sampling while this card is shown (detailUsers); a fault keeps its single amber [!] line.
ColumnLayout {
    id: root
    required property var panel

    readonly property var batt: UPower.displayDevice
    readonly property real battPct: root.batt && root.batt.isPresent
        ? (root.batt.percentage > 1 ? root.batt.percentage / 100 : root.batt.percentage) : -1
    readonly property bool charging: !!root.batt && root.batt.state === UPowerDeviceState.Charging
    readonly property bool fullBat: !!root.batt && root.batt.state === UPowerDeviceState.FullyCharged
    readonly property real battLeft: !root.batt ? 0 : root.charging ? root.batt.timeToFull
        : root.batt.state === UPowerDeviceState.Discharging ? root.batt.timeToEmpty : 0
    readonly property bool hot: SystemStats.cpuTemp > 85
    readonly property bool wideCard: root.width >= 420
    readonly property bool diskFull: SystemStats.diskSize > 0 && SystemStats.diskUsed / SystemStats.diskSize > 0.92
    property bool showDetails: false
    readonly property string faultText: BentoLogic.faultLine({
        connected: NetworkService.connected,
        lastError: NetworkService.lastError || "",
        cpuTemp: SystemStats.cpuTemp,
        battPct: root.battPct,
        charging: root.charging
    })

    spacing: 8

    function pct(v) { return v < 0 ? "—" : Math.round(Math.max(0, Math.min(1, v)) * 100) + "%" }
    function hm(seconds) {
        const m = Math.max(1, Math.round(seconds / 60))
        return m < 60 ? m + "m" : Math.floor(m / 60) + "h" + String(m % 60).padStart(2, "0")
    }

    // detailed sampling + network rates only while the card is actually shown
    readonly property bool statsLive: root.visible && (!root.panel.boxItem || !root.panel.boxItem.monolithActive)
    property bool _counted: false
    function _count(on) {
        if (on === root._counted) return
        root._counted = on
        SystemStats.detailUsers = Math.max(0, SystemStats.detailUsers + (on ? 1 : -1))
    }
    onStatsLiveChanged: root._count(root.statsLive)
    Component.onCompleted: root._count(root.statsLive)
    Component.onDestruction: root._count(false)
    NetDemand { rates: root.statsLive }

    component Tile: Rectangle {
        id: tile
        property string title: ""
        property string value: ""
        property string sub: ""
        property var values: []
        property real max: 1
        property real floor: 1
        property bool fault: false
        Layout.fillWidth: true
        implicitHeight: tileCol.implicitHeight + 14
        radius: Theme.corner(7)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
        border.width: 1
        border.color: tile.fault ? Theme.warning : Theme.outline
        Accessible.role: Accessible.StaticText
        Accessible.name: tile.title + " " + tile.value + " " + tile.sub
        ColumnLayout {
            id: tileCol
            x: 8; y: 7; width: parent.width - 16
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                BentoLabel { text: (tile.fault ? "[!] " : "") + tile.title; font.pixelSize: Theme.sizeRead; color: tile.fault ? Theme.warning : Theme.textSecondary }
                Item { Layout.fillWidth: true }
                BentoLabel { text: tile.value; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold; color: tile.fault ? Theme.warning : Theme.text }
            }
            BentoSpark { values: tile.values; max: tile.max; floor: tile.floor; color: tile.fault ? Theme.warning : Theme.prismPrimary; Layout.fillWidth: true; Layout.preferredHeight: 20 }
            BentoLabel { visible: tile.sub.length > 0; text: tile.sub; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium; color: Theme.textSecondary; Layout.fillWidth: true }
        }
    }

    BentoLabel {
        Layout.fillWidth: true
        text: qsTr("History: %1 s · sample: %2 s").arg(SystemStats.historySpanSecs).arg(SystemStats.sampleIntervalMs / 1000)
        font.pixelSize: Math.max(10, Theme.sizeRead)
        color: Theme.textSecondary
    }
    GridLayout {
        columns: root.wideCard ? 4 : 2
        rowSpacing: 6
        columnSpacing: 6
        Layout.fillWidth: true
        Tile {
            title: "CPU"
            value: SystemStats.cpuAvailable ? root.pct(SystemStats.cpu) : "—"
            sub: SystemStats.cpuMhz > 0 ? (SystemStats.cpuMhz / 1000).toFixed(2) + " GHz" : ""
            values: SystemStats.cpuHist
        }
        Tile {
            title: "Memory"
            value: SystemStats.memTotalGiB > 0 ? root.pct(SystemStats.mem) : "—"
            sub: SystemStats.memTotalGiB > 0 ? SystemStats.memUsedGiB.toFixed(1) + " / " + SystemStats.memTotalGiB.toFixed(1) + " GiB" : ""
            values: SystemStats.memHist
        }
        Tile {
            title: "Temp"
            value: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "—"
            sub: root.hot ? qsTr("throttling likely") : ""
            values: SystemStats.tempHist
            max: 100
            fault: root.hot
        }
        Tile {
            title: "GPU"
            value: root.pct(SystemStats.gpu)
            sub: SystemStats.gpu < 0 ? qsTr("no load counter") : ""
            values: SystemStats.gpuHist
        }
    }

    // compact disk bar + NET / BATTERY / DETAILS strip (keeps Telemetry crisp & never clips)
    ColumnLayout {
        spacing: 4
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            BentoLabel { text: (root.diskFull ? "[!] " : "") + qsTr("Disk"); font.pixelSize: Theme.sizeRead; color: root.diskFull ? Theme.warning : Theme.textSecondary }
            BentoLabel {
                text: SystemStats.diskSize > 0 ? P.gib(SystemStats.diskUsed) + " / " + P.gib(SystemStats.diskSize) + " GiB" : "—"
                font.pixelSize: Theme.sizeRead; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 4; radius: 2
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.1)
            Rectangle {
                width: parent.width * (SystemStats.diskSize > 0 ? SystemStats.diskUsed / SystemStats.diskSize : 0)
                height: parent.height; radius: 2
                color: root.diskFull ? Theme.warning : Theme.signal
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 4
            BentoLabel { text: "↓" + P.rate(NetworkService.rxRate) + " ↑" + P.rate(NetworkService.txRate); font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.fillWidth: true }
            BentoPillChip {
                id: batteryAction
                compact: true
                text: (root.battPct < 0 ? "Plugged in" : Math.round(root.battPct * 100) + "% " + (root.charging ? "charging" : root.fullBat ? "full" : BatteryWatch.discharging ? "on battery" : "Plugged in")) + " ›"
                label: qsTr("Battery and power profiles")
                onActivated: root.panel.openSubView("power", batteryAction.action)
            }
            BentoPillChip {
                id: detailsChip
                compact: true
                checkable: true
                active: root.showDetails
                text: root.showDetails ? qsTr("Hide") : qsTr("Details ›")
                label: root.showDetails ? qsTr("Hide per-core and process details") : qsTr("Show per-core and process details")
                onActivated: {
                    root.showDetails = !root.showDetails
                    if (root.panel && root.panel.boxItem && root.panel.boxItem.burstAt) root.panel.boxItem.burstAt(detailsChip, 28)
                }
            }
        }
    }

    // Smooth collapsible drawer for CORES, dual NET graph & TOP 3 processes
    Item {
        id: detailsWrap
        clip: true
        Layout.fillWidth: true
        Layout.preferredHeight: root.showDetails ? detailsCol.implicitHeight : 0
        opacity: root.showDetails ? 1 : 0
        visible: Layout.preferredHeight > 0.5 || root.showDetails
        Behavior on Layout.preferredHeight { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }

        ColumnLayout {
            id: detailsCol
            width: detailsWrap.width
            spacing: 8

            ColumnLayout {
                visible: SystemStats.cores.length > 0
                spacing: 3
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    BentoLabel { text: qsTr("Cores"); font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.fillWidth: true }
                    BentoLabel {
                        text: qsTr("%1 threads · peak %2").arg(SystemStats.cores.length).arg(root.pct(Math.max(0, ...SystemStats.cores)))
                        font.pixelSize: Theme.sizeRead; color: Theme.textSecondary
                    }
                }
                Row {
                    id: coreRow
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    spacing: 2
                    readonly property real barW: Math.max(2, (width - spacing * (SystemStats.cores.length - 1)) / Math.max(1, SystemStats.cores.length))
                    Repeater {
                        model: SystemStats.cores
                        Rectangle {
                            id: core
                            required property real modelData
                            width: coreRow.barW; height: 24
                            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.08)
                            Rectangle {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: Math.max(1, parent.height * core.modelData)
                                color: Theme.signal
                                opacity: 0.35 + 0.65 * core.modelData
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                spacing: 3
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    BentoLabel { text: qsTr("Network"); font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.fillWidth: true }
                    BentoLabel { text: "↓ " + P.rate(NetworkService.rxRate) + "/s"; font.pixelSize: Theme.sizeRead }
                    BentoLabel { text: "↑ " + P.rate(NetworkService.txRate) + "/s"; font.pixelSize: Theme.sizeRead; color: Theme.textSecondary }
                }
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 22
                    readonly property real peak: Math.max(65536, ...SystemStats.rxHist, ...SystemStats.txHist)
                    BentoSpark { anchors.fill: parent; values: SystemStats.rxHist; max: parent.peak; color: Theme.prismPrimary }
                    BentoSpark { anchors.fill: parent; values: SystemStats.txHist; max: parent.peak; color: Theme.textSecondary }
                }
            }

            ColumnLayout {
                visible: SystemStats.topProcs.length > 0
                spacing: 2
                Layout.fillWidth: true
                RowLayout {
                    Layout.fillWidth: true
                    BentoLabel { text: qsTr("Busiest"); font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.fillWidth: true }
                    BentoLabel { text: "CPU"; font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
                    BentoLabel { text: "Memory"; font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.preferredWidth: 50; horizontalAlignment: Text.AlignRight }
                }
                Repeater {
                    model: SystemStats.topProcs.slice(0, 3)
                    RowLayout {
                        id: proc
                        required property var modelData
                        Layout.fillWidth: true
                        BentoLabel { text: proc.modelData.name; font.pixelSize: Theme.sizeRead; font.weight: Font.Medium; Layout.fillWidth: true }
                        BentoLabel { text: proc.modelData.cpu.toFixed(1) + "%"; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
                        BentoLabel { text: proc.modelData.mem.toFixed(1) + "%"; font.pixelSize: Theme.sizeRead; color: Theme.textSecondary; Layout.preferredWidth: 50; horizontalAlignment: Text.AlignRight }
                    }
                }
            }
        }
    }

    RowLayout {
        visible: root.faultText.length > 0
        spacing: 6
        Layout.fillWidth: true
        HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
        BentoLabel { text: root.faultText; color: Theme.warning; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
    }
}
