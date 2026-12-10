pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.bento

// TimeStopwatch — start / pause / lap / reset (TimeService). While it runs the clock pill shows the elapsed time.
ColumnLayout {
    id: root
    spacing: Theme.spaceMd

    BentoLabel {
        text: TimeService.fmt(TimeService.swElapsed)
        font.pixelSize: Theme.sizeXl
        color: TimeService.swRunning ? Theme.text : Theme.textSecondary
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true
        Layout.topMargin: Theme.spaceXs
        Accessible.name: qsTr("Elapsed %1").arg(text)
    }
    RowLayout {
        spacing: Theme.spaceSm
        Layout.alignment: Qt.AlignHCenter
        IslandButton {
            text: TimeService.swRunning ? qsTr("PAUSE") : TimeService.swElapsed > 0 ? qsTr("RESUME") : qsTr("START")
            on: TimeService.swRunning
            onActivated: TimeService.swToggle()
        }
        IslandButton { text: qsTr("LAP"); enabled: TimeService.swRunning; onActivated: TimeService.swLap() }
        IslandButton { text: qsTr("RESET"); enabled: TimeService.swElapsed > 0; onActivated: TimeService.swReset() }
    }
    Rectangle { visible: TimeService.stopwatch.laps.length > 0; implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true }
    Repeater {
        model: TimeService.stopwatch.laps
        RowLayout {
            id: lap
            required property real modelData
            required property int index
            Layout.fillWidth: true
            BentoLabel { text: qsTr("LAP %1").arg(String(TimeService.stopwatch.laps.length - lap.index).padStart(2, "0")); color: Theme.textSecondary; font.pixelSize: Theme.sizeSm; Layout.fillWidth: true }
            BentoLabel { text: TimeService.fmt(lap.modelData, true); font.pixelSize: Theme.sizeSm }
        }
    }
}
