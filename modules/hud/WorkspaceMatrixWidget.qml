pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services

// WorkspaceMatrixWidget — compact HUD.05 // HYPR_TOPOLOGY (216px inner width → ~232x145 card).
// Click any window rect to focus it (supports both Hyprland Lua config and classic hyprlang via Hypr.lua).
Item {
    id: root

    property bool active: true
    property var screen: null
    property string accentName: ""
    property color accentColor: Theme.signal
    readonly property bool isAlert: false
    readonly property alias mapHitItem: mapBox

    width: 216
    height: col.implicitHeight

    readonly property var mon: screen ? Hyprland.monitorFor(screen) : Hyprland.focusedMonitor
    readonly property real monX: mon ? mon.x : 0
    readonly property real monY: mon ? mon.y : 0
    readonly property real monW: Math.max(1, (screen && screen.width) ? screen.width : (mon && mon.width ? mon.width : 1920))
    readonly property real monH: Math.max(1, (screen && screen.height) ? screen.height : (mon && mon.height ? mon.height : 1080))

    property int activeWsId: 1
    property string activeWsName: "1"
    property string focusedAddr: ""
    property string focusedClass: ""
    property var wsClients: []

    function focusWindow(addr) {
        if (!addr) return
        if (Hypr.lua) {
            Hyprland.dispatch('hl.dsp.focus({ window = "address:' + addr + '" })')
        } else {
            Hyprland.dispatch("focuswindow address:" + addr)
        }
    }

    Process {
        id: queryProc
        command: [
            "sh", "-c",
            "hyprctl activeworkspace -j 2>/dev/null; echo '---'; hyprctl activewindow -j 2>/dev/null; echo '---'; hyprctl clients -j 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("\n---\n")
                let wsId = root.activeWsId
                let wsName = root.activeWsName
                try {
                    const ws = JSON.parse(parts[0] || "{}")
                    if (ws && ws.id !== undefined) { wsId = ws.id; wsName = String(ws.name || ws.id) }
                } catch (e) {}

                let fAddr = ""
                let fCls = ""
                try {
                    const aw = JSON.parse(parts[1] || "{}")
                    if (aw && aw.address) { fAddr = aw.address; fCls = (aw.class || "").toUpperCase() }
                } catch (e) {}

                let clients = []
                try {
                    const all = JSON.parse(parts[2] || "[]")
                    if (Array.isArray(all)) {
                        for (let i = 0; i < all.length; i++) {
                            const c = all[i]
                            if (!c || !c.mapped || c.hidden) continue
                            if (!c.workspace || c.workspace.id !== wsId) continue
                            if (!c.at || !c.size || c.size[0] <= 0 || c.size[1] <= 0) continue
                            clients.push({
                                address: c.address || "",
                                cls: (c.class || "WIN").toUpperCase(),
                                title: c.title || "",
                                x: c.at[0] - root.monX,
                                y: c.at[1] - root.monY,
                                w: c.size[0],
                                h: c.size[1],
                                floating: !!c.floating,
                                active: c.address === fAddr
                            })
                        }
                    }
                } catch (e) {}

                clients.sort((a, b) => (a.floating === b.floating ? 0 : (a.floating ? 1 : -1)))
                root.activeWsId = wsId
                root.activeWsName = wsName
                root.focusedAddr = fAddr
                root.focusedClass = fCls
                root.wsClients = clients
            }
        }
    }

    Timer {
        id: debounce
        interval: 60
        onTriggered: if (root.active && !queryProc.running) queryProc.running = true
    }

    Timer {
        interval: 2000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!queryProc.running) queryProc.running = true
    }

    Connections {
        target: Hyprland
        enabled: root.active
        function onRawEvent(e) {
            if (["activewindowv2", "movewindowv2", "closewindow", "openwindow", "fullscreen",
                 "workspacev2", "focusedmonv2", "changefloatingmode", "resizewindow"].indexOf(e.name) !== -1) {
                debounce.restart()
            }
        }
    }

    component Mono: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Bold
        font.letterSpacing: 0.4
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Mono {
                text: "WS " + root.activeWsName + " // " + root.wsClients.length
                color: Theme.textSecondary
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: root.focusedClass || "EMPTY"
                color: root.focusedClass ? root.accentColor : Theme.muted
                elide: Text.ElideRight
            }
        }

        // Crisp schematic mini-map (capped at 88px tall so card stays <= 150px)
        Rectangle {
            id: mapBox
            Layout.fillWidth: true
            implicitHeight: Math.min(88, Math.round(root.width * (root.monH / root.monW)))
            color: Theme.base
            border.width: 1
            border.color: Theme.hairline
            clip: true

            Rectangle { x: Math.round(parent.width / 2); y: 1; width: 1; height: parent.height - 2; color: Theme.hairline; opacity: 0.3 }
            Rectangle { x: 1; y: Math.round(parent.height / 2); width: parent.width - 2; height: 1; color: Theme.hairline; opacity: 0.3 }

            Mono {
                visible: root.wsClients.length === 0
                anchors.centerIn: parent
                text: "NO WINDOWS ON WS " + root.activeWsName
                color: Theme.muted
                font.weight: Font.Medium
            }

            Repeater {
                model: root.wsClients

                Rectangle {
                    id: winRect
                    required property var modelData
                    readonly property real sx: (mapBox.width - 4) / root.monW
                    readonly property real sy: (mapBox.height - 4) / root.monH

                    x: Math.round(Math.max(2, Math.min(mapBox.width - 10, 2 + modelData.x * sx)))
                    y: Math.round(Math.max(2, Math.min(mapBox.height - 10, 2 + modelData.y * sy)))
                    width: Math.round(Math.max(14, Math.min(mapBox.width - x - 2, modelData.w * sx)))
                    height: Math.round(Math.max(12, Math.min(mapBox.height - y - 2, modelData.h * sy)))
                    color: modelData.active
                         ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
                         : (winMouse.containsMouse ? Theme.elevated : Theme.surface)
                    border.width: 1
                    border.color: modelData.active ? root.accentColor : (winMouse.containsMouse ? Theme.textSecondary : Theme.hairline)

                    Mono {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: (winRect.modelData.floating ? "[F] " : "") + winRect.modelData.cls
                        color: winRect.modelData.active ? Theme.text : Theme.muted
                    }

                    MouseArea {
                        id: winMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.focusWindow(winRect.modelData.address)
                    }
                }
            }
        }
    }
}
