pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services

// DeskWidgetsContent — the plain desktop widgets of the pen.dev sandbox (widgets.js, shell.css .widgets / .wg-*): bare
// typography straight on the wallpaper. A big display clock (hours : minutes) over a seconds progress bar, the date,
// and a small telemetry row — CPU sparkline (last 24 samples, one per 2 s), memory and temperature, and a battery ring
// when there is a battery. Real data: SystemStats is held only while the item is visible, the clock ticks only then.
// Plain Item so tools/pen-desk-check.mjs can mount it offscreen; DeskWidgets.qml hosts it on each screen.
Item {
    id: root
    readonly property bool live: root.visible
    readonly property bool motion: root.live && !Theme.reducedMotion
    property date now: new Date()
    property var cpuHist: []

    implicitWidth: Math.max(clockRow.implicitWidth, dateText.implicitWidth, telemetry.implicitWidth)
    implicitHeight: col.implicitHeight

    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("Desktop clock %1, %2").arg(Qt.formatTime(root.now, "hh:mm")).arg(dateText.text)

    Timer {
        interval: 1000; repeat: true; running: root.live; triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // one SystemStats refcount while shown (users > 0 starts its 2 s /proc poll), given back when hidden or destroyed
    property bool held: false
    function hold(on) {
        if (on === root.held) return
        SystemStats.users = Math.max(0, SystemStats.users + (on ? 1 : -1))
        root.held = on
        if (!on) root.cpuHist = []
    }
    onLiveChanged: root.hold(root.live)
    Component.onCompleted: root.hold(root.live)
    Component.onDestruction: root.hold(false)
    Timer {
        interval: 2000; repeat: true; running: root.live
        onTriggered: root.cpuHist = root.cpuHist.concat([SystemStats.cpuAvailable ? SystemStats.cpu : 0]).slice(-24)
    }

    function pad2(n) { return String(n).padStart(2, "0") }
    readonly property int sec: root.now.getSeconds()
    readonly property real secFrac: root.sec / 59
    readonly property var sparkPts: {
        const h = root.cpuHist, w = spark.width, ht = spark.height
        if (h.length < 2) return [Qt.point(0, ht - 1), Qt.point(w, ht - 1)]
        const step = w / (h.length - 1)
        return h.map((v, i) => Qt.point(i * step, 1 + (ht - 2) * (1 - Math.max(0, Math.min(1, v)))))
    }

    Column {
        id: col
        spacing: 0

        // clock: HH : MM in the display face, a 3 px seconds bar under it (sandbox .wg-clock, padding-bottom 14)
        Item {
            width: clockRow.implicitWidth
            height: clockRow.implicitHeight + 14
            Row {
                id: clockRow
                Repeater {
                    model: [root.pad2(root.now.getHours()), ":", root.pad2(root.now.getMinutes())]
                    Text {
                        required property string modelData
                        required property int index
                        text: modelData
                        color: Theme.text
                        // the colon blinks once a second (sandbox 2 s steps blink to 25 %); steady in reduced motion
                        opacity: index === 1 && root.motion && root.sec % 2 === 1 ? 0.25 : 1
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.sizeXl * 6             // sandbox clockSize 120 px
                        font.weight: Font.DemiBold
                        font.letterSpacing: -Theme.sizeXl * 6 * 0.03
                        font.features: Theme.fontFeatures
                        lineHeight: 0.9
                    }
                }
            }
            Rectangle {
                id: secTrack
                anchors.bottom: parent.bottom
                width: parent.width; height: 3
                color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
                Rectangle {
                    // seconds progress = a slider-style fill; scaled, never width-animated
                    width: secTrack.width; height: secTrack.height
                    color: Theme.signal
                    transform: Scale {
                        origin.x: 0
                        xScale: root.secFrac
                        Behavior on xScale {
                            enabled: root.motion && root.sec !== 0
                            NumberAnimation { duration: Theme.animMs(1000); easing.type: Easing.Linear }
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 10 }
        Text {
            id: dateText
            text: Qt.formatDate(root.now, "dddd d MMMM").toUpperCase()
            color: Theme.textSecondary
            font.family: Theme.font
            font.pixelSize: Theme.sizeLg
            font.letterSpacing: Theme.sizeLg * 0.14
        }

        Item { width: 1; height: 28 }
        Row {
            id: telemetry
            spacing: 22

            // battery ring (sandbox .wg-dial without the pointer hand: the widget is click-through)
            Item {
                visible: BatteryWatch.present
                width: visible ? 56 : 0; height: 56
                anchors.verticalCenter: parent.verticalCenter
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14); strokeWidth: 3; fillColor: "transparent"
                        PathAngleArc { centerX: 28; centerY: 28; radiusX: 25; radiusY: 25; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeColor: Theme.text; strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.FlatCap
                        PathAngleArc { centerX: 28; centerY: 28; radiusX: 25; radiusY: 25; startAngle: -90; sweepAngle: 360 * Math.max(0, BatteryWatch.pct) }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: Math.round(Math.max(0, BatteryWatch.pct) * 100) + "%"
                    color: Theme.text
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.DemiBold
                    font.features: Theme.fontFeatures
                }
            }

            Column {
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: "CPU " + (SystemStats.cpuAvailable ? Math.round(SystemStats.cpu * 100) + "%" : "--")
                    color: Theme.textSecondary
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: Theme.sizeRead * 0.1
                    font.features: Theme.fontFeatures
                }
                Shape {
                    id: spark
                    width: 160; height: 40
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: Theme.text; strokeWidth: 1.5; fillColor: "transparent"
                        joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
                        PathPolyline { path: root.sparkPts }
                    }
                }
                Text {
                    text: "MEM " + Math.round(SystemStats.mem * 100) + "%  ·  TEMP " + (SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°" : "--")
                    color: Theme.textSecondary
                    font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: Theme.sizeRead * 0.1
                    font.features: Theme.fontFeatures
                }
            }
        }
    }
}
