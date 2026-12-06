// Chameleon lock — run by tools/lock.sh as its own process: `quickshell -n -p ~/.config/quickshell/chameleon/lock/shell.qml`.
// Self-contained on purpose (no qs.* imports): a lock must not depend on the rest of the shell loading.
// Safety contract with tools/lock.sh (same design as the old halo lock):
//   - once the session is really locked (WlSessionLock.secure) it touches $XDG_RUNTIME_DIR/chameleon-lock.locked;
//     lock.sh kills it and uses hyprlock if that file doesn't appear within 4 s;
//   - it exits 0 ONLY after a successful PAM unlock; any other exit (crash, kill) → lock.sh runs hyprlock,
//     and Hyprland keeps the session locked meanwhile (misc.allow_session_lock_restore).
// Preview without locking: LOCK_PREVIEW=20 quickshell -p ~/.config/quickshell/chameleon/lock/shell.qml
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower

ShellRoot {
    id: root
    readonly property string run: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property int previewSecs: Number(Quickshell.env("LOCK_PREVIEW") || 0)
    readonly property bool preview: previewSecs > 0
    readonly property string user: Quickshell.env("USER") || ""

    // ── theme: Chameleon's tokens straight from state/theme.json (fallback = defaults) ──
    property bool reducedMotion: false
    property var tok: ({ chassisBase: "#111214", chassisSurface: "#1C1E22", chassisElevated: "#25282E", strokeHairline: "#38E5E5E5",
                         textPrimary: "#F2F2F0", textMuted: "#7A7E85", accentSignal: "#FF4D29", accentNominal: "#B8FF2C", accentWarning: "#FFB800" })
    // state lives next to lock/ (shell root/state), wherever the shell is installed
    property string matugenPath: ""
    FileView {
        path: Quickshell.shellDir + "/../state/theme.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (j.tokens) root.tok = Object.assign({}, root.tok, j.tokens)
                root.reducedMotion = Boolean(j.reducedMotion)
                root.hsl = j.hsl || {}
                root.matugenPath = j.source === "matugen" ? String(j.matugenPath || "").replace(/^~/, Quickshell.env("HOME")) : ""
            } catch (e) {}
        }
    }
    // matugen mode: same token names as Theme.pick() (top level or under .colors)
    FileView {
        path: root.matugenPath
        printErrors: false
        onLoaded: {
            try {
                const m = JSON.parse(text()), src = m.colors || m, over = {}
                for (const k in root.tok) if (src[k] || m[k]) over[k] = m[k] || src[k]
                root.tok = Object.assign({}, root.tok, over)
            } catch (e) {}
        }
    }
    // same HSL shift as services/Theme.qml shift(): hue/sat on signal+nominal only, contrast on all
    property var hsl: ({})
    function sh(v, acc) { const c = Qt.color(v), h = hsl.hue || 0, s = hsl.saturation || 0, k = hsl.contrast || 0; if (!h && !s && !k) return c
        let hu = c.hslHue < 0 ? 0 : c.hslHue, sa = c.hslSaturation; if (acc) { hu = ((hu * 360 + h) % 360 + 360) % 360 / 360; sa = Math.max(0, Math.min(1, sa * (1 + s))) }
        return Qt.hsla(hu, sa, Math.max(0, Math.min(1, 0.5 + (c.hslLightness - 0.5) * (1 + k))), c.a) }
    readonly property color cBase: sh(tok.chassisBase)
    readonly property color cSurface: sh(tok.chassisSurface)
    readonly property color cElev: sh(tok.chassisElevated)
    readonly property color cLine: sh(tok.strokeHairline)
    readonly property color cText: sh(tok.textPrimary)
    readonly property color cTextSecondary: Qt.rgba(cText.r, cText.g, cText.b, 0.65)
    readonly property color cMuted: sh(tok.textMuted)
    readonly property color cSignal: sh(tok.accentSignal, true)
    readonly property color cNominal: sh(tok.accentNominal, true)
    readonly property color cWarn: sh(tok.accentWarning)   // contrast only, hue never shifted (semantic rule)
    readonly property string font: "JetBrains Mono"
    readonly property int sizeXs: 8; readonly property int sizeSm: 9; readonly property int sizeDisplay: 40   // type scale, mirrors Theme (no qs.* here)
    // ── auth ──
    property string pass: ""
    property bool busy: false
    property int attempts: 0
    property string phase: "idle"          // idle | bad | ok
    property string failMsg: ""
    // chameleon-7m7 follow-up prompt state; the PAM conversation itself is lock/LockAuth.qml
    property string pamPrompt: ""
    property bool pamEcho: false
    property string pamInfo: ""
    property int pamAnswers: 0
    property bool previewAsked: false
    LockAuth { id: auth; lock: root }
    function unlock() {
        if (phase === "ok") return
        phase = "ok"; pass = ""; pamPrompt = ""; pamInfo = ""
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/sound.sh", "unlock"])
        outro.start()
    }
    SequentialAnimation {
        id: outro
        PauseAnimation { duration: root.reducedMotion ? 80 : 480 }
        ScriptAction { script: { if (!root.preview) lock.locked = false; Qt.quit() } }   // exit 0 = unlocked on purpose
    }
    // ── data ──
    SystemClock { id: clock; precision: SystemClock.Seconds }
    readonly property var batt: UPower.displayDevice
    readonly property string battText: !batt || !batt.isPresent ? "AC" :
        Math.round((batt.percentage > 1 ? batt.percentage / 100 : batt.percentage) * 100) + "%" +
        (batt.state === UPowerDeviceState.Charging ? " [CHG]" : "")

    // ── the lock ──
    WlSessionLock {
        id: lock
        locked: !root.preview
        onSecureChanged: if (secure) Quickshell.execDetached(["touch", root.run + "/chameleon-lock.locked"])
        WlSessionLockSurface {
            id: surf
            color: root.cBase
            Face { anchors.fill: parent; screenRef: surf.screen }
        }
    }
    Variants {
        model: root.preview ? Quickshell.screens : []
        PanelWindow {
            id: pv
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "chameleon-lock-preview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: root.cBase
            Face { anchors.fill: parent; screenRef: pv.modelData }
        }
    }
    Timer { running: root.preview; interval: root.previewSecs * 1000; onTriggered: Qt.quit() }

    component Mono: Text {
        font.family: root.font; font.features: ({ "tnum": 1 }); font.pixelSize: root.sizeSm; font.weight: Font.Bold
        font.letterSpacing: 0.8; color: root.cText
    }
    component Ticks: Item {   // L-bracket at a corner: dx/dy = direction into the frame
        id: tk
        property int dx: 1
        property int dy: 1
        property color c: root.cSignal
        width: 14; height: 14
        Rectangle { width: 14; height: 2; color: tk.c; y: tk.dy > 0 ? 0 : 12 }
        Rectangle { width: 2; height: 14; color: tk.c; x: tk.dx > 0 ? 0 : 12 }
    }

    component Face: Item {
        id: face
        property var screenRef: null
        // frozen desktop, dimmed
        Image {
            anchors.fill: parent
            source: !root.preview && face.screenRef ? "file://" + root.run + "/chameleon-lock-snap-" + face.screenRef.name + ".jpg" : ""   // preview: no snapshot exists
            fillMode: Image.PreserveAspectCrop
            cache: false
            opacity: 0.22
        }
        Rectangle { anchors.fill: parent; color: root.cBase; opacity: 0.55 }
        // faint calibration grid
        Repeater {
            model: Math.ceil(face.width / 64)
            Rectangle { required property int index; x: index * 64; width: 1; height: face.height; color: root.cLine; opacity: 0.35 }
        }
        Repeater {
            model: Math.ceil(face.height / 64)
            Rectangle { required property int index; y: index * 64; height: 1; width: face.width; color: root.cLine; opacity: 0.35 }
        }
        // screen-corner registration marks
        Ticks { x: 16; y: 16; dx: 1; dy: 1; c: root.cMuted }
        Ticks { x: face.width - 30; y: 16; dx: -1; dy: 1; c: root.cMuted }
        Ticks { x: 16; y: face.height - 30; dx: 1; dy: -1; c: root.cMuted }
        Ticks { x: face.width - 30; y: face.height - 30; dx: -1; dy: -1; c: root.cMuted }
        Mono { x: 36; y: 18; text: "SYS.LOCK // SESSION SECURED"; color: root.cSignal }
        Mono { anchors.right: parent.right; anchors.rightMargin: 36; y: 18; text: "BAT " + root.battText; color: root.cTextSecondary }
        Mono { x: 36; anchors.bottom: parent.bottom; anchors.bottomMargin: 18; color: root.cTextSecondary
               text: (face.screenRef ? face.screenRef.name : "") + " // " + face.width + "×" + face.height }

        // the panel
        Item {
            id: panel; width: 340; height: 196; anchors.centerIn: parent
            opacity: root.phase === "ok" ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: root.reducedMotion ? 0 : 120 } }
            readonly property color edge: root.phase === "bad" ? root.cWarn : root.phase === "ok" ? root.cNominal : root.cSignal
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.96)
                    strokeColor: root.cLine; strokeWidth: 1
                    startX: 8.5; startY: 0.5
                    PathLine { x: panel.width - 0.5; y: 0.5 }
                    PathLine { x: panel.width - 0.5; y: panel.height - 8.5 }
                    PathLine { x: panel.width - 8.5; y: panel.height - 0.5 }
                    PathLine { x: 0.5; y: panel.height - 0.5 }
                    PathLine { x: 0.5; y: 8.5 }
                    PathLine { x: 8.5; y: 0.5 }
                }
            }
            Ticks { x: -3; y: -3; dx: 1; dy: 1; c: panel.edge }
            Ticks { x: panel.width - 11; y: -3; dx: -1; dy: 1; c: panel.edge }
            Ticks { x: -3; y: panel.height - 11; dx: 1; dy: -1; c: panel.edge }
            Ticks { x: panel.width - 11; y: panel.height - 11; dx: -1; dy: -1; c: panel.edge }

            Column {
                x: 16; y: 14; width: panel.width - 32
                spacing: 6
                Mono { text: "AUTH // " + root.user.toUpperCase(); color: root.cTextSecondary; font.pixelSize: root.sizeXs }
                Text {
                    text: Qt.formatTime(clock.date, "hh:mm AP")
                    color: root.cText; font.family: root.font; font.features: ({ "tnum": 1 }); font.pixelSize: root.sizeDisplay; font.weight: Font.Bold
                }
                Mono { text: Qt.locale("en_US").toString(clock.date, "dddd, MMMM d").toUpperCase(); color: root.cTextSecondary }
                Item { width: 1; height: 6 }
                // password field
                Rectangle {
                    id: field
                    width: parent.width; height: 26
                    color: root.cBase
                    border.width: 1
                    border.color: root.phase === "bad" ? root.cWarn : input.activeFocus ? root.cSignal : root.cLine
                    Row {
                        x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        Repeater {
                            model: root.pamPrompt !== "" && root.pamEcho ? 0 : Math.min(root.pass.length, 28)
                            Rectangle { width: 5; height: 5; color: root.cText }
                        }
                        Mono { visible: root.pamPrompt !== "" && root.pamEcho; text: root.pass; color: root.cText }
                    }
                    Mono {
                        visible: root.pass.length === 0
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        text: root.pamPrompt !== "" ? root.pamPrompt.toUpperCase() : root.busy ? "VERIFYING…" : "ENTER PASSPHRASE"; color: root.cTextSecondary
                    }
                    Rectangle {   // blinking caret
                        visible: !root.busy && root.phase !== "ok"
                        x: 10 + Math.min(root.pass.length, 28) * 9; width: 2; height: 12; anchors.verticalCenter: parent.verticalCenter
                        color: root.cSignal
                        SequentialAnimation on opacity { running: !root.reducedMotion; loops: Animation.Infinite; NumberAnimation { to: 0; duration: 500 } NumberAnimation { to: 1; duration: 500 } }
                    }
                    TextInput {
                        id: input
                        anchors.fill: parent
                        opacity: 0
                        focus: true
                        echoMode: TextInput.Password
                        text: root.pass
                        onTextChanged: { root.pass = text; if (root.phase === "bad" && text.length) root.phase = "idle" }
                        Keys.onReturnPressed: auth.submit()
                        Keys.onEnterPressed: auth.submit()
                        Keys.onEscapePressed: {
                            if (root.pamPrompt !== "") { auth.cancelPrompt(); return }
                            root.pass = ""; if (root.preview) Qt.quit()
                        }
                        Component.onCompleted: forceActiveFocus()
                    }
                }
                // primary action: the only task on this screen
                Rectangle {
                    width: parent.width; height: 44
                    radius: 2
                    color: root.phase === "bad" ? root.cWarn : root.cSignal
                    Text {
                        anchors.centerIn: parent
                        text: root.phase === "ok" ? "UNLOCKED" : root.busy ? "VERIFYING…" : "UNLOCK"
                        color: root.cBase
                        font.family: root.font
                        font.pixelSize: root.sizeMd
                        font.weight: Font.Bold
                        font.letterSpacing: 1.4
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.busy && root.phase !== "ok"
                        cursorShape: Qt.PointingHandCursor
                        onClicked: auth.submit()
                    }
                }
                // status line: amber + stripes + [!] only on failure
                Row {
                    spacing: 8
                    Repeater {
                        model: root.phase === "bad" ? 5 : 0
                        Rectangle { width: 4; height: 8; color: root.cWarn; rotation: 30 }
                    }
                    Mono {
                        text: root.phase === "bad" ? "[!] AUTH FAILED" + (root.failMsg ? " — " + root.failMsg.toUpperCase() : "") + "  ·  ATTEMPT " + root.attempts
                            : root.phase === "ok" ? "ACCESS GRANTED" : root.pamPrompt !== "" ? "⏎ ANSWER  ·  ESC CANCELS"
                            : root.busy ? (root.pamInfo ? "PAM // " + root.pamInfo.toUpperCase() : "PAM // VERIFYING") : "ENTER PASSPHRASE · ENTER TO UNLOCK"
                        color: root.phase === "bad" ? root.cWarn : root.phase === "ok" ? root.cNominal : root.cTextSecondary
                    }
                }
            }
        }
        UnlockWipe { anchors.fill: parent; active: root.phase === "ok"; reducedMotion: root.reducedMotion; baseColor: root.cBase; lineColor: root.cLine; accentColor: root.cSignal }
    }
}
