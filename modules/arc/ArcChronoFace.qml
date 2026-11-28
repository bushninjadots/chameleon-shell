pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

ColumnLayout {
    id: root
    required property var arcWin
    visible: root.arcWin.activeFace === "chrono"
    anchors.fill: parent
    anchors.topMargin: root.arcWin.isBottom ? 24 : 2
    anchors.bottomMargin: root.arcWin.isBottom ? 2 : 24
    spacing: 7

    component Mono: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.4
    }
    component PillBtn: Rectangle {
        id: pb
        property string label: ""; property bool active: false; property bool accent: false
        signal tapped()
        implicitWidth: lbl.implicitWidth + 12; implicitHeight: 19
        color: pb.active ? Theme.signal : (ma.containsMouse ? Theme.elevated : Theme.surface)
        border.width: 1; border.color: pb.active || pb.accent ? Theme.signal : Theme.hairline
        Mono { id: lbl; anchors.centerIn: parent; text: pb.label; color: pb.active ? Theme.base : (pb.accent ? Theme.signal : Theme.text); font.pixelSize: Theme.sizeXs }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.arcWin.markInteracted(); pb.tapped() } }
    }
            RowLayout {
                Layout.fillWidth: true; spacing: 3
                PillBtn { label: "CLOCK"; active: root.arcWin.chronoSub === "clock"; Layout.fillWidth: true; onTapped: root.arcWin.chronoSub = "clock" }
                PillBtn { label: "STOPW"; active: root.arcWin.chronoSub === "stopwatch"; Layout.fillWidth: true; onTapped: root.arcWin.chronoSub = "stopwatch" }
                PillBtn { label: "TIMER"; active: root.arcWin.chronoSub === "timer"; Layout.fillWidth: true; onTapped: root.arcWin.chronoSub = "timer" }
            }

            ColumnLayout {
                visible: root.arcWin.chronoSub === "clock"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                Item { Layout.fillHeight: true }
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.arcWin.hhmm; dotSize: 4.5; dotGap: 1.8; charGap: 4.5; showOffDots: true
                }
                Mono {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(root.arcWin.nowDate, "ddd dd MMM yyyy").toUpperCase() + "  :" + root.arcWin.secStr
                    color: Theme.signal; font.pixelSize: Theme.sizeXs
                }
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 46; color: Theme.surface; border.width: 1; border.color: Theme.hairline
                    Column {
                        anchors.centerIn: parent; spacing: 3
                        Mono {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: WeatherService.conditionGlyph + " " + Math.round(WeatherService.temperature) + "°C " + WeatherService.conditionText + " // " + WeatherService.city
                        }
                        Mono {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "HI " + Math.round(WeatherService.tempHigh) + "° · LO " + Math.round(WeatherService.tempLow) + "° · WIND " + Math.round(WeatherService.windKmh) + " KM/H"
                            color: Theme.muted; font.pixelSize: Theme.sizeXs - 1; font.weight: Font.Medium
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            ColumnLayout {
                visible: root.arcWin.chronoSub === "stopwatch"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 4
                    text: ChronoService.formatMs(ChronoService.swElapsedMs, true)
                    dotSize: 3.3; dotGap: 1.5; charGap: 3.5; showOffDots: true
                    color: ChronoService.swRunning ? Theme.nominal : Theme.text
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    PillBtn { label: ChronoService.swRunning ? "PAUSE" : "START"; active: ChronoService.swRunning; Layout.fillWidth: true; onTapped: ChronoService.swStartPause() }
                    PillBtn { label: "LAP"; Layout.fillWidth: true; onTapped: ChronoService.swLap() }
                    PillBtn { label: "RST"; onTapped: ChronoService.swReset() }
                }
                Column {
                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 3
                    Repeater {
                        model: ChronoService.swLaps.slice(0, 4)
                        Mono { required property string modelData; text: "LAP " + modelData; color: Theme.textSecondary }
                    }
                    Mono { visible: ChronoService.swLaps.length === 0; text: "NO LAPS RECORDED"; color: Theme.muted }
                }
            }

            ColumnLayout {
                visible: root.arcWin.chronoSub === "timer"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6
                DotMatrixText {
                    Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 2
                    text: ChronoService.formatCountdown(ChronoService.tmRemainingMs)
                    dotSize: 4.4; dotGap: 1.8; charGap: 4.5; showOffDots: true
                    color: ChronoService.tmFinished ? Theme.signal : (ChronoService.tmRunning ? Theme.nominal : Theme.text)
                }
                Mono {
                    Layout.alignment: Qt.AlignHCenter
                    text: ChronoService.tmFinished ? "● TIMER COMPLETE" : "WHEEL DIALS MINUTES"
                    color: ChronoService.tmFinished ? Theme.signal : Theme.muted
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 3
                    PillBtn { label: "5M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(5) }
                    PillBtn { label: "10M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(10) }
                    PillBtn { label: "25M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(25) }
                    PillBtn { label: "45M"; Layout.fillWidth: true; onTapped: ChronoService.tmSetMinutes(45) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    PillBtn { label: "−1M"; onTapped: ChronoService.tmAdjustMinutes(-1) }
                    PillBtn { label: ChronoService.tmRunning ? "PAUSE" : "START"; active: ChronoService.tmRunning; Layout.fillWidth: true; onTapped: ChronoService.tmStartPause() }
                    PillBtn { label: "+1M"; onTapped: ChronoService.tmAdjustMinutes(1) }
                    PillBtn { label: "RST"; onTapped: ChronoService.tmReset() }
                }
            }
}
