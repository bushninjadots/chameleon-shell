// Standalone lock. tools/lock.sh falls back to hyprlock if setup fails.
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
ShellRoot {
    id: root
    readonly property string run: Quickshell.env("XDG_RUNTIME_DIR") || ""
    readonly property string attemptDir: Quickshell.env("CHAMELEON_LOCK_ATTEMPT") || ""
    readonly property int previewSecs: Number(Quickshell.env("LOCK_PREVIEW") || 0)
    readonly property bool preview: previewSecs > 0
    readonly property string user: Quickshell.env("USER") || ""
    // ── theme: Chameleon's tokens straight from state/theme.json (fallback = defaults) ──
    property bool reducedMotion: false
    // theme.mode "light" swaps in the Matugen file's light block (or theme.lightTokens on the fixed palette); "auto" follows
    // what the shell resolved from the wallpaper (state/lock-mode.json, services/LockModeSync.qml), else stays dark
    property bool autoLight: false
    property string mode: "dark"; property var lightTok: null; property bool lockPalette: false; property var matTok: null; property var matLight: null
    readonly property bool wantLight: mode === "light" || (mode === "auto" && autoLight)
    readonly property var tok: root.matugenPath && root.matTok ? Object.assign({}, root.baseTok, root.wantLight && root.matLight ? root.matLight : root.matTok)
        : root.wantLight && !root.lockPalette && root.lightTok ? Object.assign({}, root.baseTok, root.lightTok) : root.baseTok
    property var baseTok: ({ chassisBase: "#111214", chassisSurface: "#1C1E22", chassisElevated: "#25282E", strokeHairline: "#38E5E5E5",
                         textPrimary: "#F2F2F0", textMuted: "#7A7E85", accentSignal: "#FF4D29", accentNominal: "#B8FF2C", accentWarning: "#FFB800" })
    // state lives next to lock/ (shell root/state), wherever the shell is installed
    property string matugenPath: ""
    FileView {
        path: Quickshell.shellDir + "/../state/theme.json"
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (j.tokens) root.baseTok = Object.assign({}, root.baseTok, j.tokens)
                root.mode = String(j.mode || "dark"); root.lightTok = j.lightTokens || null; root.lockPalette = Boolean(j.lockPalette)
                root.reducedMotion = Boolean(j.reducedMotion)
                root.hsl = j.hsl || {}
                root.matugenPath = j.source === "matugen" ? String(j.matugenPath || "").replace(/^~/, Quickshell.env("HOME")) : ""
            } catch (e) {}
        }
    }
    FileView {
        path: Quickshell.shellDir + "/../state/lock-mode.json"
        printErrors: false
        onLoaded: { try { root.autoLight = JSON.parse(text()).light === true } catch (e) {} }
    }
    // matugen mode: same token names as Theme.pick() (top level or under .colors)
    FileView {
        path: root.matugenPath
        printErrors: false
        onLoaded: {
            try {
                const m = JSON.parse(text()), src = m.colors || m, over = {}, lt = {}
                for (const k in root.baseTok) { if (src[k] || m[k]) over[k] = m[k] || src[k]; if (m.light && m.light[k]) lt[k] = m.light[k] }
                root.matTok = over; root.matLight = m.light ? Object.assign({}, over, lt) : null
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
    readonly property int sizeXs: 8; readonly property int sizeSm: 9; readonly property int sizeMd: 11; readonly property int sizeDisplay: 40   // type scale, mirrors Theme (no qs.* here)
    // ── auth ──
    property string pass: ""
    property bool busy: false
    property int attempts: 0
    property string phase: "idle"          // idle | bad | ok
    property string failMsg: ""
    // chameleon-7m7 follow-up prompt state; the PAM conversation itself is lock/LockAuth.qml
    property string pamPrompt: ""; property bool pamEcho: false; property string pamInfo: ""
    property int pamAnswers: 0; property bool previewAsked: false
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
        ScriptAction { script: {
            if (root.preview) { Qt.quit(); return }
            if (!lock.secure) { root.phase = "bad"; root.failMsg = "Session lock is not secure"; return }
            if (!root.attemptDir) { lock.locked = false; Qt.quit(); return }
            authMarker.running = true
        } }
    }
    Process {
        id: authMarker
        command: ["touch", root.attemptDir + "/authenticated"]
        onExited: (code, status) => {
            if (code === 0 && status === 0 && lock.secure && root.phase === "ok") { lock.locked = false; Qt.quit() }
            else { root.phase = "bad"; root.failMsg = "Could not confirm unlock; retry authentication" }
        }
    }
    // ── data ──
    // ticks once a minute unless the chosen clock format shows seconds (less redrawing while locked)
    SystemClock { id: clock; precision: /s/.test(auth.clockFormat) ? SystemClock.Seconds : SystemClock.Minutes }
    readonly property var batt: UPower.displayDevice
    readonly property string battText: !batt || !batt.isPresent ? "AC" :
        Math.round((batt.percentage > 1 ? batt.percentage / 100 : batt.percentage) * 100) + "%" +
        (batt.state === UPowerDeviceState.Charging ? " [CHG]" : "")
    // ── the lock ──
    WlSessionLock {
        id: lock
        locked: !root.preview
        onSecureChanged: if (secure && root.attemptDir) Quickshell.execDetached(["touch", root.attemptDir + "/secure"])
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
        textFormat: Text.PlainText; font.family: root.font; font.features: ({ "tnum": 1 }); font.pixelSize: root.sizeSm; font.weight: Font.Bold
        font.letterSpacing: 0.8; color: root.cText
    }
    component Face: Item {
        id: face
        property var screenRef: null
        // frozen desktop, dimmed
        Image {
            anchors.fill: parent
            source: !root.preview && root.attemptDir && face.screenRef ? "file://" + root.attemptDir + "/snap-" + face.screenRef.name + ".jpg" : ""   // preview: no snapshot exists
            fillMode: Image.PreserveAspectCrop
            cache: false
            opacity: 0.22
        }
        Rectangle { anchors.fill: parent; color: root.cBase; opacity: 0.55 }
        // quiet monochrome corner metadata
        Mono { x: 28; y: 20; text: "SYS.LOCK // SESSION SECURED"; color: root.cTextSecondary }
        Mono { anchors.right: parent.right; anchors.rightMargin: 28; y: 20; text: "BAT " + root.battText; color: root.cTextSecondary }
        Mono { x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 20; color: root.cMuted
               text: (face.screenRef ? face.screenRef.name : "") + " // " + face.width + "×" + face.height }
        // Arrival Monolith: the orb, the passphrase capsule, the unlock pill, the status line
        Column {
            id: panelCol
            anchors.centerIn: parent
            width: 300
            spacing: 12
            opacity: root.phase === "ok" ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: root.reducedMotion ? 0 : 120 } }
            LockOrb {
                anchors.horizontalCenter: parent.horizontalCenter
                cBase: root.cBase; cSurface: root.cSurface; cText: root.cText; cTextSecondary: root.cTextSecondary
                cSignal: root.cSignal; cNominal: root.cNominal; cWarn: root.cWarn; cLine: root.cLine; font: root.font
                phase: root.phase; reducedMotion: root.reducedMotion; busy: root.busy; passLen: root.pass.length
                timeText: Qt.formatDateTime(clock.date, auth.clockFormat)   // formatDateTime: "ddd hh:mm AP" (DAY 12H) needs the date part
                dateText: Qt.locale("en_US").toString(clock.date, "dddd, MMMM d").toUpperCase()
                authLabel: "AUTH // " + root.user.toUpperCase()
            }
            // passphrase capsule: smoked glass, the border carries focus / failure
            Rectangle {
                id: field
                width: parent.width; height: 28; radius: 8
                color: Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.88)
                border.width: 1
                border.color: root.phase === "bad" ? root.cWarn : input.activeFocus ? root.cSignal : root.cLine
                Row {
                    x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Repeater {
                        model: root.pamPrompt !== "" && root.pamEcho ? 0 : Math.min(root.pass.length, 28)
                        Rectangle { width: 5; height: 5; radius: 2.5; color: root.cText }
                    }
                    Mono { visible: root.pamPrompt !== "" && root.pamEcho; text: root.pass; color: root.cText }
                }
                Mono {
                    visible: root.pass.length === 0
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    text: root.pamPrompt !== "" ? root.pamPrompt.toUpperCase() : root.busy ? "VERIFYING…" : "ENTER PASSPHRASE"; color: root.cTextSecondary
                }
                Rectangle {   // blinking caret
                    visible: !root.busy && root.phase !== "ok"
                    x: 12 + Math.min(root.pass.length, 28) * 9; width: 2; height: 12; anchors.verticalCenter: parent.verticalCenter
                    color: root.cSignal
                    // a plain on/off blink: two redraws a second, not a 60 fps fade of the whole lock surface
                    Timer { running: parent.visible && !root.reducedMotion; repeat: true; interval: 530; onTriggered: parent.opacity = parent.opacity > 0 ? 0 : 1 }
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
                width: parent.width; height: 30; radius: 15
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
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                Repeater {
                    model: root.phase === "bad" ? 5 : 0
                    Rectangle { width: 4; height: 8; color: root.cWarn; rotation: 30 }
                }
                Mono {
                    text: root.phase === "bad" ? "[!] AUTH FAILED" + (root.failMsg ? " — " + root.failMsg.toUpperCase() : "") + "  ·  ATTEMPT " + root.attempts
                        : root.phase === "ok" ? "ACCESS GRANTED" : root.pamPrompt !== "" ? "⏎ ANSWER  ·  ESC CANCELS"
                        : root.busy ? (root.pamInfo ? "PAM // " + root.pamInfo.toUpperCase() : "PAM // VERIFYING") : "ENTER TO UNLOCK"
                    color: root.phase === "bad" ? root.cWarn : root.phase === "ok" ? root.cNominal : root.cTextSecondary
                }
            }
        }
        UnlockWipe { anchors.fill: parent; z: 10; active: root.phase === "ok"; reducedMotion: root.reducedMotion; baseColor: root.cBase; lineColor: root.cLine; accentColor: root.cSignal }
    }
}
