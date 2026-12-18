pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "../bento"

// VitalsArcWidget — Monolith frameless desktop vitals widget with demand-gated SystemStats telemetry.
ColumnLayout {
    id: root
    property QtObject widgetInk: Theme
    property color accentPrimary: Theme.contrastFloor(Theme.prismPrimary)
    spacing: 8

    readonly property bool statsLive: root.visible
    property bool _held: false
    function _syncStats(on) {
        if (on === root._held) return
        root._held = on
        SystemStats.detailUsers = Math.max(0, SystemStats.detailUsers + (on ? 1 : -1))
    }
    onStatsLiveChanged: _syncStats(statsLive)
    Component.onCompleted: _syncStats(statsLive)
    Component.onDestruction: _syncStats(false)

    function pct(v) { return Math.round(Math.max(0, Math.min(1, Number(v) || 0)) * 100) + "%" }
    readonly property bool hot: SystemStats.cpuTemp > 85

    component GaugeRow: ColumnLayout {
        id: gRow
        required property string label
        required property string readout
        required property real frac
        property bool warn: false
        Layout.fillWidth: true
        spacing: 3
        RowLayout {
            Layout.fillWidth: true
            Text { text: (gRow.warn ? "[!] " : "") + gRow.label; color: gRow.warn ? root.widgetInk.warning : root.widgetInk.muted; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
            Item { Layout.fillWidth: true }
            Text { text: gRow.readout; color: gRow.warn ? root.widgetInk.warning : root.widgetInk.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.weight: Font.DemiBold; font.features: Theme.fontFeatures }
        }
        Rectangle {
            Layout.fillWidth: true; Layout.preferredHeight: 3; radius: 1.5; color: Qt.rgba(Theme.hairline.r, Theme.hairline.g, Theme.hairline.b, 0.55)
            Rectangle {
                width: Math.round(parent.width * Math.max(0, Math.min(1, gRow.frac)))
                height: parent.height; radius: 1.5
                color: gRow.warn ? root.widgetInk.warning : root.accentPrimary
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text { text: qsTr("VITALS // LIVE"); color: root.widgetInk.muted; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
        Item { Layout.fillWidth: true }
        Text {
            text: ContextProfile.current.toUpperCase()
            color: root.widgetInk.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs
        }
    }

    GaugeRow {
        label: "CPU"
        readout: SystemStats.cpuAvailable ? root.pct(SystemStats.cpu) : "—"
        frac: SystemStats.cpuAvailable ? SystemStats.cpu : 0
    }
    GaugeRow {
        label: "MEM"
        readout: SystemStats.memTotalGiB > 0 ? (SystemStats.memUsedGiB.toFixed(1) + "/" + SystemStats.memTotalGiB.toFixed(0) + "G") : "—"
        frac: SystemStats.memTotalGiB > 0 ? SystemStats.mem : 0
    }
    GaugeRow {
        label: "TEMP"
        readout: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "—"
        frac: SystemStats.cpuTemp > 0 ? Math.min(1, SystemStats.cpuTemp / 100) : 0
        warn: root.hot
    }

    BentoSpark {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 24
        values: SystemStats.cpuHist
        max: 1; floor: 1
        color: root.hot ? root.widgetInk.warning : root.accentPrimary
    }
}
