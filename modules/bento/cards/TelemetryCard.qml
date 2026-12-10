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
    readonly property string faultText: BentoLogic.faultLine({
        connected: NetworkService.connected,
        lastError: NetworkService.lastError || "",
        cpuTemp: SystemStats.cpuTemp,
        battPct: root.battPct,
        charging: root.charging
    })

    spacing: Theme.spaceMd

    function pct(v) { return v < 0 ? "—" : Math.round(Math.max(0, Math.min(1, v)) * 100) + "%" }
    function hm(seconds) {
        const m = Math.max(1, Math.round(seconds / 60))
        return m < 60 ? m + "m" : Math.floor(m / 60) + "h" + String(m % 60).padStart(2, "0")
    }

    // detailed sampling + network rates only while the card is on screen
    property bool _counted: false
    function _count(on) {
        if (on === root._counted) return
        root._counted = on
        SystemStats.detailUsers = Math.max(0, SystemStats.detailUsers + (on ? 1 : -1))
    }
    onVisibleChanged: root._count(root.visible)
    Component.onCompleted: root._count(root.visible)
    Component.onDestruction: root._count(false)
    NetDemand { rates: root.visible }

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
        implicitHeight: tileCol.implicitHeight + 12
        radius: Theme.radiusSm
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35)
        border.width: 1
        border.color: tile.fault ? Theme.warning : Theme.hairline
        Accessible.role: Accessible.StaticText
        Accessible.name: tile.title + " " + tile.value + " " + tile.sub
        ColumnLayout {
            id: tileCol
            x: 6; y: 6; width: parent.width - 12
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceXs
                BentoLabel { text: (tile.fault ? "[!] " : "") + tile.title; font.pixelSize: Theme.sizeXs; color: tile.fault ? Theme.warningInk : Theme.textSecondary }
                Item { Layout.fillWidth: true }
                BentoLabel { text: tile.value; font.pixelSize: Theme.sizeLg; color: tile.fault ? Theme.warningInk : Theme.text }
            }
            BentoSpark { values: tile.values; max: tile.max; floor: tile.floor; color: tile.fault ? Theme.warning : Theme.text; Layout.fillWidth: true; Layout.preferredHeight: 22 }
            BentoLabel { visible: tile.sub.length > 0; text: tile.sub; font.pixelSize: Theme.sizeXs; font.weight: Font.Medium; color: Theme.textSecondary; Layout.fillWidth: true }
        }
    }

    GridLayout {
        columns: root.wideCard ? 4 : 2
        rowSpacing: Theme.spaceSm
        columnSpacing: Theme.spaceSm
        Layout.fillWidth: true
        Tile {
            title: "CPU"
            value: SystemStats.cpuAvailable ? root.pct(SystemStats.cpu) : "—"
            sub: SystemStats.cpuMhz > 0 ? (SystemStats.cpuMhz / 1000).toFixed(2) + " GHz" : ""
            values: SystemStats.cpuHist
        }
        Tile {
            title: "MEM"
            value: SystemStats.memTotalGiB > 0 ? root.pct(SystemStats.mem) : "—"
            sub: SystemStats.memTotalGiB > 0 ? SystemStats.memUsedGiB.toFixed(1) + " / " + SystemStats.memTotalGiB.toFixed(1) + " GiB" : ""
            values: SystemStats.memHist
        }
        Tile {
            title: "TEMP"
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

    // a bar per CPU thread
    ColumnLayout {
        visible: SystemStats.cores.length > 0
        spacing: 3
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            BentoLabel { text: qsTr("CORES"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.fillWidth: true }
            BentoLabel {
                text: qsTr("%1 THREADS · PEAK %2").arg(SystemStats.cores.length).arg(root.pct(Math.max(0, ...SystemStats.cores)))
                font.pixelSize: Theme.sizeXs; color: Theme.textSecondary
            }
        }
        Row {
            id: coreRow
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            spacing: Theme.spaceXxs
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
                        color: Theme.text
                        opacity: 0.35 + 0.65 * core.modelData
                    }
                }
            }
        }
    }

    // network up / down
    ColumnLayout {
        spacing: 3
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            BentoLabel { text: qsTr("NET"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.fillWidth: true }
            BentoLabel { text: "↓ " + P.rate(NetworkService.rxRate) + "/s"; font.pixelSize: Theme.sizeSm }
            BentoLabel { text: "↑ " + P.rate(NetworkService.txRate) + "/s"; font.pixelSize: Theme.sizeSm; color: Theme.textSecondary }
        }
        Item {
            Layout.fillWidth: true
            implicitHeight: 24
            readonly property real peak: Math.max(65536, ...SystemStats.rxHist, ...SystemStats.txHist)
            BentoSpark { anchors.fill: parent; values: SystemStats.rxHist; max: parent.peak; color: Theme.text }
            BentoSpark { anchors.fill: parent; values: SystemStats.txHist; max: parent.peak; color: Theme.textSecondary }
        }
    }

    // root disk + battery
    GridLayout {
        columns: 2
        columnSpacing: 10
        rowSpacing: 3
        Layout.fillWidth: true
        BentoLabel { text: (root.diskFull ? "[!] " : "") + qsTr("DISK /"); font.pixelSize: Theme.sizeXs; color: root.diskFull ? Theme.warningInk : Theme.textSecondary }
        BentoLabel {
            text: SystemStats.diskSize > 0 ? P.gib(SystemStats.diskUsed) + " / " + P.gib(SystemStats.diskSize) + " GiB" : "—"
            font.pixelSize: Theme.sizeSm; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true
        }
        Rectangle {
            Layout.columnSpan: 2; Layout.fillWidth: true
            implicitHeight: 4; radius: Theme.radiusXs
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.1)
            Rectangle {
                width: parent.width * (SystemStats.diskSize > 0 ? SystemStats.diskUsed / SystemStats.diskSize : 0)
                height: parent.height; radius: Theme.radiusXs
                color: root.diskFull ? Theme.warning : Theme.text
            }
        }
        BentoLabel { text: qsTr("BATTERY"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.topMargin: Theme.spaceXs }
        BentoLabel {
            Layout.topMargin: Theme.spaceXs; Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            font.pixelSize: Theme.sizeSm
            color: root.battPct >= 0 && root.battPct < 0.15 && !root.charging ? Theme.warningInk : Theme.text
            text: (root.battPct < 0 ? "AC"
                   : Math.round(root.battPct * 100) + "% " + (root.charging ? "CHG" : root.fullBat ? "FULL" : "DIS")
                     + (root.battLeft > 0 ? " · " + root.hm(root.battLeft) : "")) + "  ›"
            PanelAction {
                id: batteryAction
                anchors.fill: parent
                label: qsTr("Battery and power profiles")
                cursorShape: Qt.PointingHandCursor
                onActivated: root.panel.openSubView("power", batteryAction)
            }
        }
    }

    // busiest processes right now
    ColumnLayout {
        visible: SystemStats.topProcs.length > 0
        spacing: Theme.spaceXxs
        Layout.fillWidth: true
        RowLayout {
            Layout.fillWidth: true
            BentoLabel { text: qsTr("TOP"); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.fillWidth: true }
            BentoLabel { text: "CPU"; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
            BentoLabel { text: "MEM"; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.preferredWidth: 40; horizontalAlignment: Text.AlignRight }
        }
        Repeater {
            model: SystemStats.topProcs.slice(0, 3)
            RowLayout {
                id: proc
                required property var modelData
                Layout.fillWidth: true
                BentoLabel { text: proc.modelData.name; font.pixelSize: Theme.sizeSm; font.weight: Font.Medium; Layout.fillWidth: true }
                BentoLabel { text: proc.modelData.cpu.toFixed(1) + "%"; font.pixelSize: Theme.sizeSm; Layout.preferredWidth: 44; horizontalAlignment: Text.AlignRight }
                BentoLabel { text: proc.modelData.mem.toFixed(1) + "%"; font.pixelSize: Theme.sizeSm; color: Theme.textSecondary; Layout.preferredWidth: 40; horizontalAlignment: Text.AlignRight }
            }
        }
    }

    RowLayout {
        visible: root.faultText.length > 0
        spacing: Theme.spaceSm
        Layout.fillWidth: true
        HazardBar { variant: "warning"; Layout.preferredWidth: 18; Layout.preferredHeight: 10 }
        BentoLabel { text: root.faultText; color: Theme.warningInk; font.pixelSize: Theme.sizeXs; Layout.fillWidth: true }
    }
}
