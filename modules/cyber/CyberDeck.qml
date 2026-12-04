import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.services
import "CyberMath.js" as CM

// CyberDeck — the telemetry deck that the rail pulls down (sandbox .cb-drawer / .cb-deck, 196 px): CPU graph (48 s),
// stats (MEM, TEMP, PROC, UPTIME, MSG), the event log and the EXEC grid. The host slides it out from behind the rail.
Item {
    id: deck
    property var cpuHist: []                   // 0..1, 2 s apart
    property var events: []
    property int procs: 0
    property real uptime: 0
    property bool motion: true
    signal logged(string tag, string msg)
    signal closeRequested()
    implicitHeight: 196
    readonly property color kInk: CM.mix(Theme.signal, Theme.muted, 0.3)
    readonly property real unit: Math.max(0, width - 40 - 66) / 4.6
    readonly property var cols: [unit * 1.3, unit * 0.8, unit * 1.5, unit * 1.0]

    Shape {   // chamfered slab (bottom-right 16 px), open at the top
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
            strokeColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)
            strokeWidth: 1
            joinStyle: ShapePath.MiterJoin
            startX: 0.5; startY: 0
            PathLine { x: 0.5; y: deck.height - 0.5 }
            PathLine { x: deck.width - 16.5; y: deck.height - 0.5 }
            PathLine { x: deck.width - 0.5; y: deck.height - 16.5 }
            PathLine { x: deck.width - 0.5; y: 0 }
        }
    }
    Column {   // scanlines
        anchors.fill: parent; anchors.bottomMargin: 16
        clip: true
        Repeater {
            model: Math.ceil(deck.height / 3)
            Item { width: deck.width; height: 3; Rectangle { y: 2; width: parent.width; height: 1; color: Qt.rgba(Theme.base.r * 0.4, Theme.base.g * 0.4, Theme.base.b * 0.4, 0.3) } }
        }
    }

    component Key: Text {
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.letterSpacing: 1.4
        color: deck.kInk
    }

    Row {
        x: 20; y: 16
        height: deck.height - 32
        spacing: 22

        Column {   // CPU // 48s
            width: deck.cols[0]; height: parent.height; spacing: 8
            Key { text: "CPU // 48s" }
            Item {
                id: graph
                width: parent.width; height: parent.height - 20
                Repeater {
                    model: 4
                    Rectangle { required property int index; y: index * graph.height / 4; width: graph.width; height: 1; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.15) }
                }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12)
                        PathSvg { path: CM.graphPath(deck.cpuHist, graph.width, graph.height, true) || "M0 0" }
                    }
                    ShapePath {
                        strokeColor: Theme.signal; strokeWidth: 1.5; fillColor: "transparent"
                        PathSvg { path: CM.graphPath(deck.cpuHist, graph.width, graph.height, false) || "M0 0" }
                    }
                }
            }
        }

        Column {   // stats
            width: deck.cols[1]
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Repeater {
                model: [
                    { k: "MEM", v: Math.round(SystemStats.mem * 100) + "%", p: SystemStats.mem },
                    { k: "TEMP", v: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°C" : "--", p: SystemStats.cpuTemp > 0 ? SystemStats.cpuTemp / 100 : -1 },
                    { k: "PROC", v: String(deck.procs), p: -1 },
                    { k: "UPTIME", v: CM.pad2(Math.floor(deck.uptime / 3600)) + ":" + CM.pad2(Math.floor(deck.uptime / 60) % 60) + ":" + CM.pad2(deck.uptime % 60), p: -1 },
                    { k: "MSG", v: String(NotificationService.unreadCount), p: -1 }
                ]
                Column {
                    required property var modelData
                    width: parent.width; spacing: 2
                    Row {
                        spacing: 8
                        Key { width: 56; text: modelData.k }
                        Text { text: modelData.v; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; color: Theme.text }
                    }
                    Item {
                        visible: modelData.p >= 0
                        width: parent.width; height: 6
                        Rectangle { y: 2; width: parent.width; height: 2; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.1) }
                        Rectangle { y: 2; width: parent.width * CM.clamp(modelData.p, 0, 1); height: 2; color: Theme.signal }
                    }
                }
            }
        }

        Column {   // EVENT LOG
            width: deck.cols[2]; spacing: 8
            Key { text: "EVENT LOG" }
            Repeater {
                model: deck.events.slice(0, 7)
                Row {
                    id: line
                    required property var modelData
                    required property int index
                    width: deck.cols[2]; height: 14; spacing: 10; clip: true
                    opacity: index === 0 ? 1 : 0.7
                    Text { text: line.modelData.t; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; color: Theme.textSecondary }
                    Text { width: 34; text: line.modelData.tag; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; color: Theme.nominal }
                    Text { width: line.width - 140; elide: Text.ElideRight; text: line.modelData.msg; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; color: Theme.text }
                }
            }
        }

        Column {   // EXEC
            width: deck.cols[3]; spacing: 8
            Key { text: "EXEC" }
            Grid {
                columns: 2; spacing: 5
                Repeater {
                    model: [
                        { c: "overview", l: "OVERVIEW" }, { c: "walls", l: "WALLPAPERS" }, { c: "term", l: "NEW TERM" },
                        { c: "focus", l: NotificationService.dnd ? "FOCUS: ON" : "FOCUS MODE" }, { c: "purge", l: "PURGE MSG" }, { c: "link", l: "LINK CHECK" }
                    ]
                    Item {
                        id: btn
                        required property var modelData
                        width: (deck.cols[3] - 5) / 2; height: 26
                        activeFocusOnTab: true
                        readonly property bool lit: ma.containsMouse || activeFocus
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.l
                        Accessible.onPressAction: deck.exec(modelData.c)
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { deck.exec(btn.modelData.c); event.accepted = true }
                        }
                        Shape {
                            anchors.fill: parent
                            ShapePath {
                                fillColor: btn.lit ? Theme.signal : "transparent"
                                strokeColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.35)
                                strokeWidth: 1
                                startX: 0.5; startY: 0.5
                                PathLine { x: btn.width - 0.5; y: 0.5 }
                                PathLine { x: btn.width - 0.5; y: btn.height * 0.7 }
                                PathLine { x: btn.width - 6.5; y: btn.height - 0.5 }
                                PathLine { x: 0.5; y: btn.height - 0.5 }
                                PathLine { x: 0.5; y: 0.5 }
                            }
                        }
                        Text {
                            x: 8; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 12; elide: Text.ElideRight
                            text: btn.modelData.l
                            font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.letterSpacing: 1
                            color: btn.lit ? Theme.base : Theme.text
                        }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: deck.exec(btn.modelData.c) }
                    }
                }
            }
        }
    }

    function exec(c) {
        if (c === "overview") { Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen; deck.closeRequested() }
        else if (c === "walls") { Ui.wallpaperOpen = !Ui.wallpaperOpen; deck.closeRequested() }
        else if (c === "term") {
            const term = Quickshell.env("TERMINAL") || "kitty"
            Quickshell.execDetached([Quickshell.shellDir + "/tools/app-run.sh", term])
            deck.logged("PROC", term + " SPAWN REQUESTED")
        }
        else if (c === "focus") NotificationService.setDnd(!NotificationService.dnd)
        else if (c === "purge") { NotificationService.dismissAll(); deck.logged("MSG", "BUFFER PURGED") }
        else if (c === "link") { NetworkService.refreshStatus(); deck.logged("NET", "LINK " + NetworkService.state + (NetworkService.ssid ? " // " + NetworkService.ssid : "")) }
    }
}
