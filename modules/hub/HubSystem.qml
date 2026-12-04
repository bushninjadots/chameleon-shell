pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.relay

// HubSystem — the Control Hub's system panel (Ui.controlHubView "system") on real data: SystemStats (CPU, clock,
// per-thread load, memory, temperature, GPU busy, root disk, top processes) and SysInfoService's fastfetch facts.
// Refcount holds (RelayHold) on SystemStats.users / detailUsers and SysInfoService.users while `live`, so nothing
// polls while the panel is closed. "Open btop" runs the Command Deck's curated btop row (tools/deck-run.sh tui btop)
// and only shows when btop answers --version.
HubSection {
    id: sys
    required property var host
    property bool live: true
    readonly property string panelKind: "system"
    property bool hasBtop: false

    faultline: sys.host.faultline
    title: qsTr("System")

    RelayHold { target: SystemStats; when: sys.live }
    RelayHold { target: SystemStats; key: "detailUsers"; when: sys.live }
    RelayHold { target: SysInfoService; when: sys.live }

    Process {
        running: sys.live && !sys.hasBtop
        command: ["btop", "--version"]
        onExited: code => sys.hasBtop = code === 0
    }

    function gib(bytes) { return (Number(bytes) / 1073741824).toFixed(0) }
    readonly property bool hot: SystemStats.cpuTemp >= 90

    headerRight: HubButton {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        visible: sys.hasBtop
        text: qsTr("Open btop")
        label: qsTr("Open the btop system monitor in a terminal")
        pixelSize: Theme.sizeMd
        onClicked: {
            Quickshell.execDetached([Quickshell.shellDir + "/tools/deck-run.sh", "tui", "btop"])
            sys.host.closeRequested()
        }
    }

    component Meter: Item {
        id: m
        property string name: ""
        property string valueText: ""
        property real value: 0
        property bool fault: false
        width: parent ? parent.width : 0
        implicitHeight: 40
        Accessible.role: Accessible.ProgressBar
        Accessible.name: m.name
        Accessible.description: m.valueText
        HubText {
            y: 4
            text: m.name
            font.pixelSize: Theme.sizeLg
            font.weight: Font.DemiBold
            Accessible.ignored: true
        }
        HubText {
            y: 4
            anchors.right: parent.right
            text: (m.fault ? "[!] " : "") + m.valueText
            color: m.fault ? Theme.warning : Theme.textSecondary
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeMd
            Accessible.ignored: true
        }
        Rectangle {
            y: 30; width: m.width; height: 3; radius: 1.5
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
        }
        Rectangle {
            y: 30; height: 3; radius: 1.5
            width: m.width * Math.max(0, Math.min(1, m.value))
            color: m.fault ? Theme.warning : Theme.text
        }
    }

    Item { width: 1; height: 6 }
    Meter {
        name: qsTr("CPU")
        value: SystemStats.cpu
        valueText: !SystemStats.cpuAvailable ? "—"
                 : Math.round(SystemStats.cpu * 100) + "%" + (SystemStats.cpuMhz > 0 ? " · " + (SystemStats.cpuMhz / 1000).toFixed(1) + " GHz" : "")
    }
    Row {
        id: cores
        width: parent.width
        height: SystemStats.cores.length ? 22 : 0
        visible: SystemStats.cores.length > 0
        spacing: 2
        Accessible.ignored: true
        Repeater {
            model: SystemStats.cores
            Item {
                required property var modelData
                width: Math.max(2, (cores.width - cores.spacing * (SystemStats.cores.length - 1)) / Math.max(1, SystemStats.cores.length))
                height: 16
                Rectangle { anchors.fill: parent; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: parent.height * Math.max(0, Math.min(1, Number(parent.modelData) || 0))
                    color: Theme.textSecondary
                }
            }
        }
    }
    Meter {
        name: qsTr("Memory")
        value: SystemStats.mem
        valueText: SystemStats.memTotalGiB > 0
                 ? SystemStats.memUsedGiB.toFixed(1) + " / " + SystemStats.memTotalGiB.toFixed(1) + " GiB" : "—"
    }
    Meter {
        name: qsTr("Temperature")
        value: SystemStats.cpuTemp / 100
        fault: sys.hot
        valueText: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + " °C" : "—"
    }
    Meter {
        visible: SystemStats.gpu >= 0
        name: qsTr("GPU")
        value: Math.max(0, SystemStats.gpu)
        valueText: Math.round(Math.max(0, SystemStats.gpu) * 100) + "%"
    }
    Meter {
        visible: SystemStats.diskSize > 0
        name: qsTr("Disk /")
        value: SystemStats.diskSize > 0 ? SystemStats.diskUsed / SystemStats.diskSize : 0
        valueText: sys.gib(SystemStats.diskUsed) + " / " + sys.gib(SystemStats.diskSize) + " GiB"
    }

    Item { width: 1; height: 10; visible: SystemStats.topProcs.length > 0 }
    HubText {
        visible: SystemStats.topProcs.length > 0
        text: qsTr("TOP PROCESSES")
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeXs
        font.letterSpacing: 0.4
    }
    Repeater {
        model: SystemStats.topProcs
        Item {
            id: proc
            required property var modelData
            width: parent ? parent.width : 0
            height: 22
            Accessible.role: Accessible.StaticText
            Accessible.name: qsTr("%1, CPU %2 percent, memory %3 percent").arg(proc.modelData.name).arg(Math.round(proc.modelData.cpu)).arg(Math.round(proc.modelData.mem))
            HubText {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - stats.width - 8
                text: proc.modelData.name
                Accessible.ignored: true
            }
            HubText {
                id: stats
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("CPU %1%  MEM %2%").arg(proc.modelData.cpu.toFixed(1)).arg(proc.modelData.mem.toFixed(1))
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeSm
                Accessible.ignored: true
            }
        }
    }

    Item { width: 1; height: 12; visible: SysInfoService.rows.length > 0 }
    Repeater {
        model: SysInfoService.rows
        Item {
            id: fact
            required property var modelData
            width: parent ? parent.width : 0
            height: 22
            Accessible.role: Accessible.StaticText
            Accessible.name: fact.modelData.key + ": " + fact.modelData.value
            HubText {
                anchors.verticalCenter: parent.verticalCenter
                width: 86
                text: fact.modelData.key
                color: Theme.textSecondary
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeXs
                Accessible.ignored: true
            }
            HubText {
                x: 94
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 94
                text: fact.modelData.value
                font.pixelSize: Theme.sizeMd
                Accessible.ignored: true
            }
        }
    }
    HubText {
        visible: SysInfoService.error === "missing"
        text: qsTr("Install fastfetch for system facts")
        color: Theme.textSecondary
        font.pixelSize: Theme.sizeMd
    }
}
