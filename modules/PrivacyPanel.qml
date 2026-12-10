pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// PrivacyPanel — Super+O: mic, camera, DNS shield, clipboard guard and share mode, plus who is using the
// mic / camera / screen right now. All logic stays in ~/.config/hypr/backends/privacy-backend.py
// (`state` → JSON; `mic`, `cam on|off`, `dns on|off`, `set KEY true|false`); this is only the face.
// Keyboard: ↑↓ / JK / Tab to select, Enter/Space toggles, Esc closes. Refreshes every 3 s while open.
Scope {
    id: root
    readonly property string backend: Quickshell.env("HOME") + "/.config/hypr/backends/privacy-backend.py"
    readonly property string panicScript: Quickshell.env("HOME") + "/.config/hypr/scripts/panic.sh"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    property var st: null
    property string readError: ""
    property int currentIndex: 0
    property string busy: ""                       // row id while its command runs

    // usage entries may be strings or {app|name}; show the names
    function names(list) { return (list || []).map(x => typeof x === "string" ? x : (x.app || x.name || "?")) }

    readonly property var rows: {
        const s = st || {}
        const dns = s.dns || {}
        // panic.sh's notice says "Super+O → All clear": offer it first while panic mode is on
        const panic = s.panic ? [{ id: "panic", label: "PANIC MODE", on: true, onText: "ALL CLEAR ⏎", offText: "", run: [root.panicScript, "clear"],
                                   detail: "mic and camera were cut; restore them" }] : []
        return panic.concat([
            { id: "mic",   label: "MICROPHONE", on: !s.mic_muted, onText: "LIVE", offText: "MUTED", args: ["mic"],
              detail: names((s.usage || {}).mic).join(", ") || "not in use" },
            { id: "cam",   label: "CAMERA", on: !s.cam_off, onText: "CONNECTED", offText: "UNPLUGGED", args: ["cam", s.cam_off ? "on" : "off"],
              detail: names((s.usage || {}).cam).join(", ") || "not in use" },
            { id: "dns",   label: "DNS SHIELD", on: !!dns.on, onText: "ON", offText: s.setup ? "OFF" : "NOT SET UP", args: s.setup ? ["dns", dns.on ? "off" : "on"] : null,
              detail: s.setup ? (dns.today || 0) + " blocked today" : "run privacy-root-setup.sh once" },
            { id: "clip",  label: "CLIPBOARD GUARD", on: !!s.clipguard, onText: "ON", offText: "OFF", args: ["set", "clipguard", s.clipguard ? "false" : "true"],
              detail: "clears copied secrets" },
            { id: "share", label: "SHARE MODE", on: !!s.share_mode, onText: "ON", offText: "OFF", args: ["set", "share_mode", s.share_mode ? "false" : "true"],
              detail: "screen: " + (names((s.usage || {}).screen).join(", ") || "not shared") }
        ])
    }

    function move(d) { currentIndex = (currentIndex + d + rows.length) % rows.length }
    function toggle(i) {
        const r = rows[i]
        if (!r || !(r.args || r.run) || runner.running) return
        busy = r.id
        runner.command = r.run || ["python3", root.backend].concat(r.args)
        runner.running = true
    }

    Connections {
        target: Ui
        function onPrivacyOpenChanged() {
            if (!Ui.privacyOpen) return
            root.currentIndex = 0
            root.st = null                       // never show the previous visit's sample as live
            root.readError = ""
            stater.running = true
            keyBox.forceActiveFocus()
        }
    }
    Process {
        id: stater
        command: ["python3", root.backend, "state"]
        onExited: code => { if (code !== 0) root.readError = qsTr("Sensor backend unavailable") }
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.st = JSON.parse(text); root.readError = "" }
                catch (e) { root.readError = qsTr("The privacy backend returned unreadable data. Check ~/.config/hypr/backends/privacy-backend.py.") }
            }
        }
    }
    Process {
        id: runner
        property string _err: ""
        stderr: StdioCollector { onStreamFinished: runner._err = text.trim() }
        onExited: code => {
            root.busy = ""
            if (code !== 0) root.readError = runner._err || qsTr("The sensor change failed. Try again, or check ~/.config/hypr/backends/privacy-backend.py.")
            runner._err = ""
            stater.running = true
        }
    }
    Timer { interval: 3000; repeat: true; running: Ui.privacyOpen; onTriggered: if (!stater.running) stater.running = true }

    component Label: ChamLabel {}

    PanelWindow {
        id: win
        visible: Ui.privacyOpen
        screen: root.screenNow
        anchors.top: true
        anchors.right: true
        margins.top: Math.max(12, ShellState.topBarReservedHeight + 8)
        margins.right: 8
        implicitWidth: 340
        implicitHeight: Math.max(60, Math.round(frame.implicitHeight))
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-privacy"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        HyprlandFocusGrab { windows: [win]; active: win.visible; onCleared: Ui.privacyOpen = false }

        HudFrame {
            id: frame
            width: win.implicitWidth
            frameStyle: (ShellState.bar("top").shape || "") === "notch" ? "cockpit" : "hairline"

            ColumnLayout {
                width: frame.width - frame.padding * 2
                spacing: Theme.spaceSm
                PanelHeader {
                    Layout.fillWidth: true
                    eyebrow: "SYS.PRIVACY"
                    title: qsTr("Privacy")
                    onCloseRequested: Ui.privacyOpen = false
                }
                Item {
                    id: keyBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: col.implicitHeight
                    focus: true
                Keys.onUpPressed: root.move(-1)
                Keys.onDownPressed: root.move(1)
                Keys.onTabPressed: root.move(1)
                Keys.onBacktabPressed: root.move(-1)
                Keys.onReturnPressed: root.toggle(root.currentIndex)
                Keys.onEnterPressed: root.toggle(root.currentIndex)
                Keys.onSpacePressed: root.toggle(root.currentIndex)
                Keys.onEscapePressed: Ui.privacyOpen = false
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_K) { root.move(-1); e.accepted = true }
                    else if (e.key === Qt.Key_J) { root.move(1); e.accepted = true }
                }

                ColumnLayout {
                    id: col
                    width: parent.width
                    spacing: Theme.spaceXs

                    Label {
                        visible: root.readError.length > 0 || root.st === null
                        text: root.readError ? "[!] " + root.readError : "READING SENSORS…"
                        color: root.readError ? Theme.warningInk : Theme.muted
                    }

                    Repeater {
                        model: root.st === null ? [] : root.rows
                        Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === root.currentIndex
                            readonly property bool usable: !!(modelData.args || modelData.run)
                            // a live mic/camera that something is using reads as signal; off states stay muted
                            readonly property color stateColor: modelData.id === "panic" ? Theme.warning
                                                              : !usable ? Theme.muted : modelData.on ? Theme.nominal : Theme.muted
                            Layout.fillWidth: true
                            implicitHeight: 32
                            color: selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.14)
                                 : (rowMouse.containsMouse ? Theme.surface : Theme.base)
                            border.width: 1
                            border.color: selected ? Theme.signal : Theme.hairline
                            opacity: root.readError.length > 0 ? 0.55 : usable ? 1 : 0.6
                            Rectangle { visible: row.selected; width: 2; height: parent.height; color: Theme.signal }

                            Column {
                                x: 10; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - stateTag.width - 30
                                spacing: Theme.spaceXxs
                                Label { text: row.modelData.label; color: row.selected ? Theme.text : Theme.textSecondary }
                                Label {
                                    width: parent.width; elide: Text.ElideRight
                                    text: row.modelData.detail
                                    color: Theme.muted; font.pixelSize: Theme.sizeXs; font.weight: Font.Normal
                                }
                            }
                            Rectangle {
                                id: stateTag
                                anchors.right: parent.right; anchors.rightMargin: Theme.spaceMd
                                anchors.verticalCenter: parent.verticalCenter
                                width: tagText.implicitWidth + 12; height: 16
                                color: "transparent"
                                border.width: 1
                                border.color: row.stateColor
                                Label {
                                    id: tagText
                                    anchors.centerIn: parent
                                    text: root.busy === row.modelData.id ? "…" : (row.modelData.on ? row.modelData.onText : row.modelData.offText)
                                    color: row.stateColor
                                    font.pixelSize: Theme.sizeXs
                                }
                            }
                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: row.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onEntered: root.currentIndex = row.index
                                onClicked: root.toggle(row.index)
                            }
                            Accessible.role: Accessible.Button
                            Accessible.name: row.modelData.label + ": " + (row.modelData.on ? row.modelData.onText : row.modelData.offText)
                            Accessible.onPressAction: root.toggle(row.index)
                        }
                    }
                }
                }
                KeyHints {
                    Layout.fillWidth: true
                    hints: [{ k: "↑↓/JK", t: qsTr("choose") }, { k: "⏎", t: qsTr("toggle") }, { k: "Esc", t: qsTr("close") }]
                }
            }
        }
    }
}
