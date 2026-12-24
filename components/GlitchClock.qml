import QtQuick
import Quickshell.Io
import qs.services
import "Flip.js" as CM

// GlitchClock — the multi-mode glitch clock (from the Neon Noir rail): time / system uptime / hex epoch. cycle() moves
// to the next mode and letter-flips the digits in; chromatic fringes in both accents sit 1 px either side.
// pixelSize sets the main digits (default Theme.sizeXl * 1.33); compact drops the date column.
Row {
    id: clk
    property bool live: true                   // ticks while shown (data)
    property bool motion: true
    property int mode: 0
    property var now: ChronoService.zoned(new Date())
    property real uptime: 0
    property real pixelSize: Math.round(Theme.sizeXl * 1.33)
    property bool compact: false
    property bool twelveHour: false             // the hours of a 12-hour clock
    readonly property var parts: CM.clockParts(mode, now, uptime, twelveHour)
    readonly property string modeName: ["time", "uptime", "hex epoch"][mode]
    spacing: 4

    function cycle() { clk.mode = (clk.mode + 1) % 3; clk.tick(); dec.play() }
    function tick() { clk.now = ChronoService.zoned(new Date()); if (clk.mode === 1) uptimeFile.reload() }

    Timer { interval: 1000; repeat: true; running: clk.live; triggeredOnStart: true; onTriggered: clk.tick() }
    FileView {
        id: uptimeFile
        path: "/proc/uptime"; blockLoading: true; printErrors: false
        onLoaded: clk.uptime = parseFloat(text().split(" ")[0]) || 0
    }
    FlipDecoder { id: dec; target: clk.parts.t; motion: clk.motion; autoPlay: clk.mode !== 2 }

    Item {
        width: main.implicitWidth; height: main.implicitHeight
        anchors.verticalCenter: parent.verticalCenter
        Text { x: -1; text: dec.shown; font: main.font; color: Theme.nominal; opacity: 0.45 }
        Text { x: 1; text: dec.shown; font: main.font; color: Theme.signal; opacity: 0.45 }
        Text {
            id: main
            text: dec.shown
            font.family: Theme.fontMono
            font.pixelSize: clk.pixelSize
            font.letterSpacing: 1
            color: Theme.text
        }
    }
    Text {
        visible: clk.parts.s.length > 0
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: clk.pixelSize <= 14 ? 1 : 2
        text: clk.parts.s
        font.family: Theme.fontMono; font.pixelSize: Math.max(Theme.sizeXs, Math.round(clk.pixelSize * 0.72))
        color: Theme.nominal
    }
    Text {
        visible: !clk.compact
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: clk.pixelSize <= 14 ? 1 : 3
        leftPadding: 4
        text: clk.parts.d
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.1
        color: Theme.textSecondary
    }
}
