import QtQuick
import Quickshell.Io
import qs.services
import "CyberMath.js" as CM

// CyberClock — multi-mode CRT clock (sandbox .cb-clock): time / system uptime / hex epoch. A mode change decodes the
// digits in and glitches the slot; chromatic fringes in both accents sit 1 px either side of the digits.
// Display size: Theme.sizeXl * 1.33 (= the sandbox's 24 px; the scale tops out at sizeXl).
Row {
    id: clk
    property bool live: true                   // ticks while shown (data)
    property bool motion: true
    property int mode: 0
    property var now: new Date()
    property real uptime: 0
    readonly property var parts: CM.clockParts(mode, now, uptime)
    readonly property string modeName: ["time", "uptime", "hex epoch"][mode]
    spacing: 4

    function cycle() { clk.mode = (clk.mode + 1) % 3; clk.tick(); dec.play() }
    function tick() { clk.now = new Date(); uptimeFile.reload() }   // the deck shows uptime too

    Timer { interval: 1000; repeat: true; running: clk.live; triggeredOnStart: true; onTriggered: clk.tick() }
    FileView {
        id: uptimeFile
        path: "/proc/uptime"; blockLoading: true; printErrors: false
        onLoaded: clk.uptime = parseFloat(text().split(" ")[0]) || 0
    }
    CyberDecoder { id: dec; target: clk.parts.t; motion: clk.motion; autoPlay: clk.mode !== 2 }

    Item {
        width: main.implicitWidth; height: main.implicitHeight
        anchors.verticalCenter: parent.verticalCenter
        Text { x: -1; text: dec.shown; font: main.font; color: Theme.nominal; opacity: 0.45 }
        Text { x: 1; text: dec.shown; font: main.font; color: Theme.signal; opacity: 0.45 }
        Text {
            id: main
            text: dec.shown
            font.family: Theme.fontMono
            font.pixelSize: Math.round(Theme.sizeXl * 1.33)
            font.letterSpacing: 1
            color: Theme.text
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 2
        width: 14
        text: clk.parts.s
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeLg
        color: Theme.nominal
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 3
        leftPadding: 4
        text: clk.parts.d
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.letterSpacing: 1.1
        color: Theme.textSecondary
    }
}
