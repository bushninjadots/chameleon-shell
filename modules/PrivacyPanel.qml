pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// PrivacyPanel — Super+O: the microphone, share mode, clipboard and panic switches, plus who is using the mic / camera /
// screen right now. All logic stays in tools/privacy.py (`state` → JSON; `mic`, `pref KEY true|false`, `panic go|clear`),
// which hands over to ~/.config/hypr/backends/privacy-backend.py where there is one: that adds a camera switch, a DNS shield
// and a clipboard guard (`cam on|off`, `dns on|off`, `set KEY true|false`). This is only the face.
// Keyboard: ↑↓ / JK / Tab to select, Enter/Space toggles, Esc closes. Refreshes every 3 s while open.
Scope {
    id: root
    readonly property string backend: Quickshell.shellDir + "/tools/privacy.py"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    property var st: null
    property string readError: ""
    property string runError: ""                   // the last command that failed; kept until the next one or a new visit
    property bool _again: false                    // a reading that began before the command ended is old: read once more
    function read() { if (stater.running) _again = true; else stater.running = true }
    property int currentIndex: 0
    property string busy: ""                       // row id while its command runs

    // usage entries may be strings or {app|name}; show the names
    function names(list) { return (list || []).map(x => typeof x === "string" ? x : (x.app || x.name || "?")) }

    // without a backend of the user's own: only what works without root
    function builtinRows(s) {
        const usage = s.usage || {}, cam = names(usage.cam), mic = s.mic_muted
        return [
            { id: "mic",   label: "Microphone", on: mic === false, onText: "Allowed", offText: mic === null ? "None" : "Muted", args: mic === null ? null : ["mic"],
              detail: names(usage.mic).join(", ") || "not in use" },
            { id: "cam",   label: "Camera", on: cam.length > 0, onText: "In use", offText: "Free", args: null, detail: cam.join(", ") || "not in use" },
            { id: "share", label: "Share mode", on: s.share_mode, onText: "On", offText: "Off", args: ["pref", "share_mode", String(!s.share_mode)],
              detail: names(usage.screen).length ? "screen: " + names(usage.screen).join(", ") : "no pop-ups while you share your screen" },
            { id: "clip",  label: "Clear clipboard", on: s.clear_on_lock, onText: "On", offText: "Off", args: ["pref", "clear_on_lock", String(!s.clear_on_lock)],
              detail: "and its history, when the screen locks" }
        ].concat(s.panic ? [] : [{ id: "panicGo", label: "Panic", on: false, onText: "", offText: "Go", args: ["panic", "go"],
              detail: "mute, wipe the clipboard, lock" }])
    }

    readonly property var rows: {
        const s = st || {}
        const dns = s.dns || {}
        // the way back from panic mode comes first
        const panic = s.panic ? [{ id: "panic", label: "Panic mode", on: true, onText: "All clear ⏎", offText: "", args: ["panic", "clear"],
                                   detail: s.builtin ? "microphones were muted; restore them" : "mic and camera were cut; restore them" }] : []
        if (s.builtin) return panic.concat(builtinRows(s))
        return panic.concat([
            { id: "mic",   label: "Microphone", on: !s.mic_muted, onText: "Allowed", offText: "Muted", args: ["mic"],
              detail: names((s.usage || {}).mic).join(", ") || "not in use" },
            { id: "cam",   label: "Camera", on: !s.cam_off, onText: "Connected", offText: "Unplugged", args: ["cam", s.cam_off ? "on" : "off"],
              detail: names((s.usage || {}).cam).join(", ") || "not in use" },
            { id: "dns",   label: "DNS shield", on: !!dns.on, onText: "On", offText: s.setup ? "Off" : "Not set up", args: s.setup ? ["dns", dns.on ? "off" : "on"] : null,
              detail: s.setup ? (dns.today || 0) + " blocked today" : "run privacy-root-setup.sh once" },
            { id: "clip",  label: "Clipboard guard", on: !!s.clipguard, onText: "On", offText: "Off", args: ["set", "clipguard", s.clipguard ? "false" : "true"],
              detail: "clears copied secrets" },
            { id: "share", label: "Share mode", on: !!s.share_mode, onText: "On", offText: "Off", args: ["set", "share_mode", s.share_mode ? "false" : "true"],
              detail: "screen: " + (names((s.usage || {}).screen).join(", ") || "not shared") }
        ])
    }

    function move(d) { currentIndex = (currentIndex + d + rows.length) % rows.length }
    function toggle(i) {
        const r = rows[i]
        if (!r || !r.args || runner.running) return
        busy = r.id
        runError = ""
        runner.command = ["python3", root.backend].concat(r.args)
        runner.running = true
    }

    Connections {
        target: Ui
        function onPrivacyOpenChanged() {
            if (!Ui.privacyOpen) return
            root.currentIndex = 0
            root.st = null                       // never show the previous visit's sample as live
            root.readError = ""
            root.runError = ""
            root.read()
        }
    }
    Process {
        id: stater
        command: ["python3", root.backend, "state"]
        onExited: code => {
            if (code !== 0) root.readError = qsTr("Sensor backend unavailable")
            if (root._again) { root._again = false; Qt.callLater(root.read) }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.st = JSON.parse(text); root.readError = "" }
                catch (e) { root.readError = qsTr("Sensor backend returned invalid data") }
            }
        }
    }
    Process {
        id: runner
        property string _err: ""
        stderr: StdioCollector { onStreamFinished: runner._err = text.trim() }
        onExited: code => {
            root.busy = ""
            if (code !== 0) root.runError = runner._err || qsTr("Sensor command failed")
            runner._err = ""
            root.read()
        }
    }
    Timer { interval: 3000; repeat: true; running: Ui.privacyOpen; onTriggered: if (!stater.running) stater.running = true }

    component Label: ChamLabel {}

    // built only while open: zero items, bindings or layer surface when the panel is closed
    LazyLoader {
        active: Ui.privacyOpen
        PanelWindow {
            id: win
            visible: true
            screen: root.screenNow
            anchors.top: true
            anchors.right: true
            readonly property real room: Shadows.room      // around the panel, for its shadow
            margins.top: Ui.panelTop - room   // the layer already starts below the bar's reserved strip
            margins.right: Ui.panelInset - room
            implicitWidth: 340 + 2 * room
            implicitHeight: Math.max(60, Math.round(frame.implicitHeight)) + 2 * room
            mask: Region { item: frame }
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "chameleon-privacy"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            CornerClaim { name: "privacy"; active: win.visible; screen: win.screen; x1: win.screen ? win.screen.width - Ui.panelInset - 340 : 0; x2: x1 + 340 }
            HyprlandFocusGrab { windows: [win]; active: win.visible; onCleared: Ui.privacyOpen = false }
            // a fresh window each open: take key focus once it is mapped (Exclusive focus alone can race the grab)
            onVisibleChanged: if (visible) Qt.callLater(() => { if (keyBox) keyBox.forceActiveFocus() })

            PanelShadows {}
            PointerInkLayer { anchors.fill: frame; z: 55; active: win.visible }
            HudFrame {
                id: frame
                x: win.room; y: win.room
                width: 340
                radiusOverride: Theme.corner(10)
                frameStyle: (ShellState.bar("top").shape || "") === "notch" ? "cockpit" : "hairline"

                ColumnLayout {
                    width: frame.width - frame.padding * 2
                    spacing: 6
                    PanelHeader {
                        Layout.fillWidth: true
                        title: qsTr("Privacy")
                        onCloseRequested: Ui.privacyOpen = false
                    }
                    Item {
                        id: keyBox
                        SpokenChoice {
                            readonly property var at: root.st ? root.rows[root.currentIndex] : null
                            active: win.visible; text: at ? at.label + ": " + (at.on ? at.onText : at.offText) : ""
                        }
                        Layout.fillWidth: true
                        Layout.preferredHeight: col.implicitHeight
                        focus: true
                        Component.onCompleted: forceActiveFocus()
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
                        spacing: 4

                        Label {
                            readonly property string fault: root.readError || root.runError
                            visible: fault.length > 0 || root.st === null
                            Layout.fillWidth: true; wrapMode: Text.Wrap
                            text: fault ? "[!] " + fault : qsTr("Checking…")
                            color: fault ? Theme.warning : Theme.muted
                        }

                        Repeater {
                            model: root.st === null ? [] : root.rows
                            Rectangle {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property bool selected: index === root.currentIndex
                                readonly property bool usable: !!modelData.args
                                // a live mic/camera that something is using reads as signal; off states stay muted
                                readonly property color stateColor: modelData.id === "panic" ? Theme.warning
                                                                  : !usable ? Theme.muted : modelData.on ? Theme.nominal : Theme.muted
                                Layout.fillWidth: true
                                implicitHeight: Math.max(42, words.implicitHeight + 12)
                                radius: Theme.corner(6)
                                // smoked-glass row: a translucent surface over the HudFrame, hairline edge from the ink so it
                                // holds on light and dark Matugen schemes alike
                                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, rowMouse.containsMouse ? 0.78 : 0.5)
                                border.width: 1
                                border.color: selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.55)
                                                       : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
                                opacity: root.readError.length > 0 ? 0.55 : usable ? 1 : 0.6
                                clip: true
                                Rectangle {   // ink bleed: the focus colour soaking in from the rail, left to right
                                    anchors.fill: parent; anchors.margins: 1; radius: parent.radius - 1
                                    opacity: row.selected ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: Theme.animMove; easing.type: Easing.OutCubic } }
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.26) }
                                        GradientStop { position: 0.45; color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.08) }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }
                                Rectangle {   // the 2 px focus rail
                                    x: 1; y: 6; width: 2; height: parent.height - 12; radius: 1
                                    color: Theme.signal
                                    opacity: row.selected ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: Theme.animQuick; easing.type: Easing.OutCubic } }
                                }

                                Column {
                                    id: words
                                    x: 12; anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - stateTag.width - 30
                                    spacing: 2
                                    Label { text: row.modelData.label; font.pixelSize: Theme.sizeRead; color: row.selected ? Theme.text : Theme.textSecondary }
                                    Label {
                                        width: parent.width; wrapMode: Text.Wrap
                                        text: row.modelData.detail
                                        color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; font.weight: Font.Normal
                                    }
                                }
                                Rectangle {
                                    id: stateTag
                                    anchors.right: parent.right; anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: tagText.implicitWidth + 16; height: 20; radius: height / 2
                                    // pill: tinted fill + crisp edge; nominal = on/healthy, warning = panic (always with [!])
                                    color: Qt.rgba(row.stateColor.r, row.stateColor.g, row.stateColor.b, row.modelData.on && row.usable ? 0.16 : 0.06)
                                    border.width: 1
                                    border.color: row.stateColor
                                    Label {
                                        id: tagText
                                        anchors.centerIn: parent
                                        text: root.busy === row.modelData.id ? "…"
                                            : (row.modelData.id === "panic" ? "[!] " : "") + (row.modelData.on ? row.modelData.onText : row.modelData.offText)
                                        color: row.modelData.on && row.usable ? Theme.onTint(row.stateColor, 0.16) : row.stateColor
                                        font.pixelSize: Theme.sizeRead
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
                                Accessible.description: row.modelData.detail
                                Accessible.selected: row.selected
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
}
