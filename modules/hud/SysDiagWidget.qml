import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// SysDiagWidget — HUD.01 // SYSTEM_DIAGNOSTICS: CPU, MEM, TEMP meters + live numbers + BarcodeStamp.
// Holds SystemStats.users refcount strictly while active === true.
Item {
    id: root

    property bool active: true
    readonly property bool isAlert: SystemStats.cpuTemp > 85

    width: 276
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
        font.letterSpacing: 0.6
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 8

        // CPU
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Mono { text: "CPU"; color: Theme.muted; Layout.preferredWidth: 30 }
            SegmentedMeter {
                Layout.fillWidth: true
                implicitHeight: 14
                padding: 3
                segments: 16
                variant: "signal"
                value: SystemStats.cpu
            }
            Mono {
                text: String(Math.round(SystemStats.cpu * 100)).padStart(3, " ") + "%"
                color: SystemStats.cpu > 0.85 ? Theme.signal : Theme.text
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
            }
        }

        // MEM
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Mono { text: "MEM"; color: Theme.muted; Layout.preferredWidth: 30 }
                SegmentedMeter {
                    Layout.fillWidth: true
                    implicitHeight: 14
                    padding: 3
                    segments: 16
                    variant: "signal"
                    value: SystemStats.mem
                }
                Mono {
                    text: String(Math.round(SystemStats.mem * 100)).padStart(3, " ") + "%"
                    Layout.preferredWidth: 36
                    horizontalAlignment: Text.AlignRight
                }
            }
            Mono {
                Layout.alignment: Qt.AlignRight
                text: SystemStats.memTotalGiB > 0
                    ? SystemStats.memUsedGiB.toFixed(1) + " / " + SystemStats.memTotalGiB.toFixed(0) + " GiB"
                    : "—"
                color: Theme.muted
                font.pixelSize: Theme.sizeXs
                font.weight: Font.Medium
            }
        }

        // TEMP
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Mono { text: "TMP"; color: Theme.muted; Layout.preferredWidth: 30 }
            SegmentedMeter {
                Layout.fillWidth: true
                implicitHeight: 14
                padding: 3
                segments: 16
                variant: root.isAlert ? "warning" : "nominal"
                value: SystemStats.cpuTemp > 0 ? Math.max(0, Math.min(1, (SystemStats.cpuTemp - 25) / 75)) : 0
            }
            Mono {
                text: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "—"
                color: root.isAlert ? Theme.warning : Theme.text
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }

        // Barcode + thermal status
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            BarcodeStamp {
                width: 96
                barHeight: 12
                label: "SYS.DIAG // LIVE"
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: root.isAlert ? "[!] THERMAL HIGH" : "THERMAL // OK"
                color: root.isAlert ? Theme.warning : Theme.nominal
                font.pixelSize: Theme.sizeXs
            }
        }
    }
}
