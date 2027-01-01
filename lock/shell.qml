// Standalone lock. tools/lock.sh falls back to hyprlock if setup fails.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
import "Seal.js" as Seal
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
    readonly property var tok: root.worn ? Object.assign({}, root.baseTok, root.worn) : root.matugenPath && root.matTok ? Object.assign({}, root.baseTok, root.wantLight && root.matLight ? root.matLight : root.matTok)
        : root.wantLight && !root.lockPalette && root.lightTok ? Object.assign({}, root.baseTok, root.lightTok) : root.baseTok
    property var baseTok: ({ chassisBase: "#111214", chassisSurface: "#1C1E22", chassisElevated: "#25282E", strokeHairline: "#38E5E5E5",
                         textPrimary: "#F2F2F0", textMuted: "#7A7E85", accentSignal: "#FF4D29", accentNominal: "#B8FF2C", accentWarning: "#FFB800" })
    // state lives next to lock/ (shell root/state), wherever the shell is installed
    property string matugenPath: ""
    FileView {
        id: themeIn
        path: Quickshell.shellDir + "/../state/theme.json"
        blockLoading: true                 // reduced motion has to be known before anything moves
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
    // what the shell tells the lock (services/LockModeSync.qml): light or dark, the Sleeper's colours, and how many notifications wait. Never their text
    property int unread: 0; property var sleeperTones: []
    property var worn: null; property real dimText: 0.65      // the colours the desktop shows, ready to use; without them they are worked out here from theme.json
    FileView {
        path: Quickshell.shellDir + "/../state/lock-mode.json"
        blockLoading: true; printErrors: false; watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { const j = JSON.parse(text()); root.autoLight = j.light === true; root.unread = Math.max(0, Math.floor(Number(j.unread) || 0))
            root.sleeperTones = Array.isArray(j.sleeper) && j.sleeper.length === 3 && j.sleeper.every(c => /^#[0-9a-f]{6}$/i.test(c)) ? j.sleeper : []
            const w = j.colours; root.worn = w && typeof w === "object" && Object.keys(root.baseTok).every(k => /^#([0-9a-f]{6}|[0-9a-f]{8})$/i.test(w[k])) ? w : null
            root.dimText = Math.max(0.5, Math.min(1, Number(j.dim) || 0.65)) } catch (e) {} }
    }
    property bool sleeper: true            // hud.sleeper.lock: the figure behind the time (SleeperFigure.qml)
    FileView {
        id: hudIn
        path: Quickshell.shellDir + "/../state/hud.json"
        blockLoading: true; printErrors: false
        onLoaded: { try { root.sleeper = (JSON.parse(text()).sleeper || {}).lock !== false } catch (e) {} }
    }
    readonly property string sleeperFile: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/chameleon/sleeper-figure.png"
    FileView { id: sleeperIn; path: root.sleeperFile + ".ok"; blockLoading: true; printErrors: false; property bool here: false; onLoaded: here = true }
    property string wallpaper: ""
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/chameleon/wallpaper"
        printErrors: false
        onLoaded: { const w = text().trim(); root.wallpaper = /^\/[^\n\r]+\.(png|jpe?g|webp|bmp)$/i.test(w) ? "file://" + w.split("/").map(encodeURIComponent).join("/") : "" }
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
    function sh(v, acc) { const c = Qt.color(v), h = hsl.hue || 0, s = hsl.saturation || 0, k = hsl.contrast || 0; if (worn || !h && !s && !k) return c
        let hu = c.hslHue < 0 ? 0 : c.hslHue, sa = c.hslSaturation; if (acc) { hu = ((hu * 360 + h) % 360 + 360) % 360 / 360; sa = Math.max(0, Math.min(1, sa * (1 + s))) }
        return Qt.hsla(hu, sa, Math.max(0, Math.min(1, 0.5 + (c.hslLightness - 0.5) * (1 + k))), c.a) }
    readonly property color cBase: sh(tok.chassisBase)
    readonly property color cSurface: sh(tok.chassisSurface)
    readonly property color cElev: sh(tok.chassisElevated)
    readonly property color cLine: sh(tok.strokeHairline)
    readonly property color cText: sh(tok.textPrimary)
    readonly property color cTextSecondary: Qt.rgba(cText.r, cText.g, cText.b, dimText)
    readonly property color cMuted: sh(tok.textMuted)
    readonly property color cSignal: sh(tok.accentSignal, true)
    readonly property color cNominal: sh(tok.accentNominal, true)
    readonly property color cWarn: sh(tok.accentWarning)   // contrast only, hue never shifted (semantic rule)
    readonly property string font: "JetBrains Mono"
    readonly property int sizeNote: 14; readonly property int sizeBody: 16; readonly property int sizeTitle: 20   // read from further away than a bar
    // ── auth ──
    property string pass: ""
    property bool busy: false
    property int attempts: 0
    property string phase: "idle"          // idle | bad | ok
    property string failMsg: ""
    // chameleon-7m7 follow-up prompt state; the PAM conversation itself is lock/LockAuth.qml
    property string pamPrompt: ""; property bool pamEcho: false; property string pamInfo: ""
    property int pamAnswers: 0; property bool previewAsked: false
    LockAuth { id: pamAuth; lock: root }
    property bool caps: false
    readonly property string message: phase === "bad" ? "[!] " + (failMsg || "Wrong password") + ". Attempt " + attempts + "."
        : phase === "ok" ? "Unlocked" : pamPrompt !== "" ? pamPrompt : busy ? (pamInfo || "Checking")
        : (pass === "" ? "Type your password" : "") + (caps ? (pass === "" ? ". " : "") + "Caps Lock is on" : "")
    function cancel() {
        if (pamPrompt !== "") { pamAuth.cancelPrompt(); return }
        pass = ""; if (preview) Qt.quit()
    }

    // ── the ink, and the window that pours it over the desktop ──
    // Leaving: the ring closes and the ink holds still, a window with the same picture opens under the lock, the lock lets
    // go, and that window's ink drains off the live desktop. `patience` ends the wait for it whatever the window does.
    InkSeal {
        id: ink
        reducedMotion: root.reducedMotion; phase: root.phase; busy: root.busy; passLen: root.pass.length
        timeText: Qt.formatDateTime(clock.date, pamAuth.clockFormat)   // formatDateTime: "ddd hh:mm AP" (DAY 12H) needs the date part
        finger: root.busy && Seal.wantsFinger(root.pamInfo)
        sleeper: root.sleeper && sleeperIn.here; inkLevel: pamAuth.inkLevel
        onQChanged: if (q >= 1 && root.gone) Qt.quit()
        onBreathChanged: { if (breath !== "in") root.forget(); if (breath === "" && root.gone) Qt.quit() }
    }
    // coming: only when asked for (tools/lock.sh --pour). Everything else, sleep above all, locks at once
    readonly property bool pourIn: !preview && Quickshell.env("LOCK_POUR") === "1" && !ink.still
    property bool armed: !pourIn
    property bool over: pourIn             // the window over the desktop is up
    property bool gone: false              // the lock has let go
    Timer { running: !root.armed; interval: Seal.COVER; onTriggered: root.armed = true }
    // with the Sleeper the lock closes at once, over a picture of the desktop that he then draws in (tools/lock.sh took it)
    readonly property bool inhale: attemptDir !== "" && Quickshell.env("LOCK_BREATH") === "1"
    Component.onCompleted: { themeIn.waitForJob(); hudIn.waitForJob(); pamAuth.ready(); sleeperIn.waitForJob(); ink.begin(pourIn, inhale); if (ink.breath !== "in") forget() }
    function forget() { if (inhale) Quickshell.execDetached(["rm", "-f", "--"].concat(Quickshell.screens.map(s => attemptDir + "/breath-" + s.name + ".ppm"))) }

    function unlock() {
        if (phase === "ok") return
        phase = "ok"; pass = ""; pamPrompt = ""; pamInfo = ""
        Quickshell.execDetached([Quickshell.shellDir + "/../tools/sound.sh", "unlock"])
        green.start(); patience.start()
    }
    function refuse(why) { green.stop(); patience.stop(); over = false; ink.hold = false; phase = "bad"; failMsg = why }
    readonly property bool overReady: !over || windows.instances.every(w => w.drawn)
    Timer { id: green; interval: ink.still ? 80 : 240; onTriggered: { if (!ink.still) { ink.hold = true; root.over = true } root.release(false) } }
    Timer { id: patience; interval: 700; onTriggered: root.release(true) }
    onOverReadyChanged: if (overReady && phase === "ok" && !green.running) release(false)
    function release(now) {
        if (phase !== "ok" || gone || authMarker.running || (!overReady && !now)) return
        patience.stop()
        if (preview) { letGo(); return }
        if (!lock.secure) { refuse("Session lock is not secure"); return }
        if (!attemptDir) { letGo(); return }
        authMarker.running = true
    }
    function letGo() {
        gone = true; lock.locked = false
        if (ink.still || !over) { Qt.quit(); return }
        ink.hold = false; ink.drain(); leave.start()
    }
    Timer { id: leave; interval: ink.sleeper ? 4000 : 2000; onTriggered: Qt.quit() }     // the ink stopped moving for some reason: never stay over the desktop
    Process {
        id: authMarker
        command: ["touch", root.attemptDir + "/authenticated"]
        onExited: (code, status) => {
            if (code === 0 && status === 0 && lock.secure && root.phase === "ok") root.letGo()
            else root.refuse("Could not confirm the unlock")
        }
    }
    // ── data ──
    // ticks once a minute unless the chosen clock format shows seconds (less redrawing while locked)
    SystemClock { id: clock; precision: /s/.test(pamAuth.clockFormat) ? SystemClock.Seconds : SystemClock.Minutes }
    readonly property var batt: UPower.displayDevice
    readonly property string battText: !batt || !batt.isPresent ? "" :
        "Battery " + Math.round((batt.percentage > 1 ? batt.percentage / 100 : batt.percentage) * 100) + "%" +
        (batt.state === UPowerDeviceState.Charging ? ", charging" : "")
    readonly property string dateText: Qt.locale("en_GB").toString(clock.date, "dddd d MMMM")
    // ── the lock ──
    WlSessionLock {
        id: lock
        locked: !root.preview && root.armed
        onSecureChanged: if (secure) {
            if (root.attemptDir) Quickshell.execDetached(["touch", root.attemptDir + "/secure"])
            ink.covered(); root.over = false
        }
        WlSessionLockSurface {
            id: surf
            color: root.cBase
            SealFace { anchors.fill: parent; look: root; seal: ink; auth: pamAuth; screenRef: surf.screen; typing: true }
        }
    }
    Variants {
        id: windows
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            property bool drawn: false               // a frame of it is with the compositor
            onVisibleChanged: drawn = false
            readonly property bool takesKeys: root.phase !== "ok"
            screen: modelData
            visible: root.preview || root.over
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "chameleon-lock-pour"       // Hyprland draws it without its own fade (HyprGlassConfig.js)
            WlrLayershell.keyboardFocus: takesKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: takesKeys ? null : nothing
            Region { id: nothing }
            color: "transparent"
            SealFace { anchors.fill: parent; look: root; seal: ink; auth: pamAuth; screenRef: win.modelData; typing: win.takesKeys; pouring: true; onDrawn: win.drawn = win.visible }
        }
    }
    Timer { running: root.preview; interval: root.previewSecs * 1000; onTriggered: Qt.quit() }
}
