import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// SysDiagWidget — compact HUD.01 // SYSTEM_DIAGNOSTICS (216px inner width → ~232x132 card).
Item {
    id: root

    property bool active: true
    property string accentName: ""
    property color accentColor: Theme.signal
    readonly property bool isAlert: SystemStats.cpuTemp > 85

    width: 216
    height: col.implicitHeight

    property bool _statsHeld: false
    function _syncStats() {
        if (active && !_statsHeld) { SystemStats.users++; _statsHeld = true }
        else if (!active && _statsHeld) { SystemStats.users--; _statsHeld = false }
    }
    onActiveChanged: _syncStats()
    Component.onCompleted: _syncStats()
    Component.onDestruction: if (_statsHeld) { SystemStats.users--; _statsHeld = false }

    component Mono: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.4
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 4

        // CPU
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Mono { text: "CPU"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 24 }
            SegmentedMeter {
                Layout.fillWidth: true
                implicitHeight: 9
                padding: 2
                gap: 1
                segments: 16
                variant: "signal"
                activeColor: root.accentColor
                value: SystemStats.cpu
            }
            Mono {
                text: String(Math.round(SystemStats.cpu * 100)).padStart(3, " ") + "%"
                color: SystemStats.cpu > 0.85 ? root.accentColor : Theme.text
                Layout.preferredWidth: 28
                horizontalAlignment: Text.AlignRight
            }
        }

        // MEM
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Mono { text: "MEM"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 24 }
            SegmentedMeter {
                Layout.fillWidth: true
                implicitHeight: 9
                padding: 2
                gap: 1
                segments: 16
                variant: "signal"
                activeColor: root.accentColor
                value: SystemStats.mem
            }
            Mono {
                text: String(Math.round(SystemStats.mem * 100)).padStart(3, " ") + "%"
                Layout.preferredWidth: 28
                horizontalAlignment: Text.AlignRight
            }
        }

        // TEMP
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Mono { text: "TMP"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 24 }
            SegmentedMeter {
                Layout.fillWidth: true
                implicitHeight: 9
                padding: 2
                gap: 1
                segments: 16
                variant: root.isAlert ? "warning" : "nominal"
                value: SystemStats.cpuTemp > 0 ? Math.max(0, Math.min(1, (SystemStats.cpuTemp - 25) / 75)) : 0
            }
            Mono {
                text: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°" : "—"
                color: root.isAlert ? Theme.warning : Theme.text
                Layout.preferredWidth: 28
                horizontalAlignment: Text.AlignRight
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

        // Compact footer telemetry + barcode
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            BarcodeStamp {
                width: 58
                showLabel: false
                barHeight: 10
                accentColor: root.accentColor
            }
            Mono {
                text: SystemStats.memTotalGiB > 0
                    ? SystemStats.memUsedGiB.toFixed(1) + "/" + SystemStats.memTotalGiB.toFixed(0) + "G"
                    : "—"
                color: Theme.muted
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Medium
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: root.isAlert ? "[!] TEMP" : "OK"
                color: root.isAlert ? Theme.warning : Theme.nominal
                font.pixelSize: Theme.sizeXs
            }
        }
    }
}
