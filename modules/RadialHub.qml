pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.services
import qs.components
import "../components/radial/polarMath.mjs" as PM
import "../components/radial/polarMotion.mjs" as PMot
import "../components/radial/polarPaint.mjs" as PP

// RadialHub — Zero-Click Spatial Radial Instrument + Hold-Flick Pie Menu + Live Center Search.
//   • Hover any quadrant (80ms dwell) → auto-expands that quadrant with OutCubic 110ms bloom (no clicks!)
//   • Hold-and-release flick: `cfg openRadialHold` on press, `cfg releaseRadialHold` on release
//   • Instant hotkeys: `1–8` execute immediately; `←/↓/↑/→` or `Tab` switch quadrants; `Space` swaps quadrant module
//   • Unmodified Wheel spins active fan (OutQuint heavy inertia, zero bounce; leaves Super+Scroll to Hyprland)
//   • Start typing any letter → live center polar fuzzy search across DesktopEntries, folders, repos, commands
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property var rcfg: ShellState.radial || ShellState.defaultRadial
    readonly property var slotKeys: ["leftFan", "rightActions", "bottomArcs", "bottomRightGraph"]
    readonly property var allModes: ["projects-github", "music", "wallpapers-theme", "folders", "quick-settings"]
    readonly property var modeLabels: ({
        "projects-github": "GIT",
        "music": "MUSIC",
        "wallpapers-theme": "WALL",
        "folders": "DIRS",
        "quick-settings": "QUICK"
    })

    readonly property real hubW: 900
    readonly property real hubH: 580
    readonly property real cx: hubW * 0.5
    readonly property real cy: hubH * 0.5

    property int activeQuadrant: Number(rcfg.activeQuadrant) || 0
    property int pendingQuadrant: -1
    property int selectedIndex: 0
    property bool pointerInOuter: false
    property string query: ""
    property var launcherUsage: ({})

    // Motion states (zero idle burn: animTimer stops when settled)
    property real apertureRaw: 0
    property real apertureEased: 0
    property var bloomState: PMot.createBloom()
    property var wheelState: PMot.createWheelState()
    property var reticleState: PMot.createReticle(PM.quadrantSpan(0).mid)

    readonly property string activeMode: {
        const sl = (rcfg && rcfg.slots) || {}
        return sl[slotKeys[activeQuadrant]] || "projects-github"
    }
    readonly property bool searchActive: query.trim().length > 0
    readonly property var player: {
        const ps = Mpris.players.values
        return ps.find(p => p.isPlaying) || ps[0] || null
    }
    readonly property bool needsSpectrum: Ui.radialOpen && !searchActive && activeMode === "music" && player !== null && player.isPlaying

    // Share Launcher.qml's state/launcher.json frecency
    FileView {
        id: usageFile
        path: Quickshell.shellDir + "/state/launcher.json"
        printErrors: false
        onLoaded: { try { const p = JSON.parse(text()); if (p && typeof p === "object") root.launcherUsage = p } catch (e) {} }
    }

    // Strict refcounting on visibility
    property bool _refsHeld: false
    property bool _specHeld: false
    function _syncRefs() {
        const open = Ui.radialOpen
        if (open && !_refsHeld) {
            GitHubService.users++; FolderService.users++; SystemStats.users++; _refsHeld = true
            WallpaperService.scan()
        } else if (!open && _refsHeld) {
            GitHubService.users = Math.max(0, GitHubService.users - 1)
            FolderService.users = Math.max(0, FolderService.users - 1)
            SystemStats.users = Math.max(0, SystemStats.users - 1)
            _refsHeld = false
        }
        if (needsSpectrum && !_specHeld) { AudioService.spectrumUsers++; _specHeld = true }
        else if (!needsSpectrum && _specHeld) { AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1); _specHeld = false }
    }
    onNeedsSpectrumChanged: _syncRefs()
    Component.onDestruction: {
        if (_refsHeld) {
            GitHubService.users = Math.max(0, GitHubService.users - 1)
            FolderService.users = Math.max(0, FolderService.users - 1)
            SystemStats.users = Math.max(0, SystemStats.users - 1)
            _refsHeld = false
        }
        if (_specHeld) { AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1); _specHeld = false }
    }

    Connections {
        target: Ui
        function onRadialOpenChanged() {
            root._syncRefs()
            dwellTimer.stop()
            root.pendingQuadrant = -1
            if (Ui.radialOpen) {
                root.query = ""
                root.selectedIndex = 0
                root.pointerInOuter = false
                root.bloomState = PMot.triggerBloom()
                root.reticleState = PMot.snapReticle(root.reticleState, PM.quadrantSpan(root.activeQuadrant).mid)
                animTimer.start()
                keyCatcher.forceActiveFocus()
            } else {
                Ui.radialHold = false
                animTimer.start()
            }
        }
        function onRadialHoldRelease() {
            // Hold-and-release flick: execute currently aimed outer item immediately, zero clicks!
            Ui.radialHold = false
            if (root.pointerInOuter && root.selectedIndex >= 0 && root.selectedIndex < root.currentItems.length) {
                const target = root.currentItems[root.selectedIndex]
                Ui.radialOpen = false
                root.executeItem(target, false)
            } else {
                Ui.radialOpen = false
            }
        }
    }

    // 80ms hover dwell timer to expand quadrant without clicking
    Timer {
        id: dwellTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (root.pendingQuadrant >= 0 && root.pendingQuadrant !== root.activeQuadrant && !root.searchActive) {
                root.setQuadrant(root.pendingQuadrant)
            }
            root.pendingQuadrant = -1
        }
    }

    function setQuadrant(q) {
        const next = ((q % 4) + 4) % 4
        if (next === activeQuadrant) return
        activeQuadrant = next
        selectedIndex = 0
        ShellState.set("radial", "activeQuadrant", next)
        bloomState = PMot.triggerBloom()
        reticleState = PMot.snapReticle(reticleState, PM.quadrantSpan(next).mid)
        animTimer.start()
        hubCanvas.requestPaint()
    }

    function cycleQuadrantMode(q) {
        const slotKey = slotKeys[q]
        const cur = ((rcfg && rcfg.slots) || {})[slotKey] || "projects-github"
        const nextMode = allModes[(allModes.indexOf(cur) + 1) % allModes.length]
        ShellState.set("radial", "slots." + slotKey, nextMode)
        selectedIndex = 0
        bloomState = PMot.triggerBloom()
        animTimer.start()
        hubCanvas.requestPaint()
    }

    function fuzzyScore(q, text) {
        const a = q.toLowerCase(), b = String(text || "").toLowerCase()
        if (!a || !b) return 0
        if (b === a) return 200
        if (b.indexOf(a) === 0) return 120
        if (b.indexOf(a) !== -1) return 80
        let qi = 0, score = 0
        for (let i = 0; i < b.length && qi < a.length; i++) {
            if (b[i] === a[qi]) { qi++; score += 10 }
        }
        return qi === a.length ? score : 0
    }

    readonly property var currentItems: {
        if (root.searchActive) {
            const q = root.query.trim()
            const hits = []
            const apps = DesktopEntries.applications.values || []
            for (let i = 0; i < apps.length; i++) {
                const app = apps[i]
                if (!app || app.noDisplay) continue
                const s = Math.max(fuzzyScore(q, app.name), fuzzyScore(q, app.genericName), fuzzyScore(q, app.id), fuzzyScore(q, app.comment))
                if (s > 0) {
                    const u = (root.launcherUsage[app.id] || {}).count || 0
                    hits.push({ kind: "app", label: (app.name || "").toUpperCase(), sub: "APP", score: s + Math.min(40, u * 4), entry: app })
                }
            }
            const flds = FolderService.entries || []
            for (let i = 0; i < flds.length; i++) {
                const s = fuzzyScore(q, flds[i].name + " " + flds[i].path)
                if (s > 0) hits.push({ kind: "folder", label: flds[i].name.toUpperCase(), sub: "DIR", score: s + 15, path: flds[i].expandedPath })
            }
            const rps = GitHubService.repos || []
            for (let i = 0; i < rps.length; i++) {
                const s = fuzzyScore(q, rps[i].slug + " " + rps[i].name)
                if (s > 0) hits.push({ kind: "repo", label: rps[i].name.toUpperCase(), sub: "GIT", score: s + 20, repo: rps[i] })
            }
            const cmds = [
                { id: "cfg", label: "SYS.CFG", sub: "SETTINGS" },
                { id: "edit", label: "LIVE BAR EDITOR", sub: "LAYOUT" },
                { id: "wall", label: "WALLPAPERS", sub: "SWITCHER" },
                { id: "lock", label: "LOCK SCREEN", sub: "SESSION" },
                { id: "reload", label: "RELOAD HYPRLAND", sub: "COMPOSITOR" }
            ]
            for (let i = 0; i < cmds.length; i++) {
                const s = fuzzyScore(q, cmds[i].label + " " + cmds[i].sub)
                if (s > 0) hits.push({ kind: "cmd", label: cmds[i].label, sub: cmds[i].sub, score: s + 10, cmdId: cmds[i].id })
            }
            hits.sort((a, b) => b.score - a.score)
            return hits.slice(0, 8)
        }

        const m = root.activeMode
        if (m === "projects-github") {
            const out = []
            const rps = GitHubService.repos || []
            for (let i = 0; i < rps.length; i++) {
                const r = rps[i]
                const tag = (r.branch || "main") + (r.dirtyCount > 0 ? " *" + r.dirtyCount : "") + (r.unpushedCount > 0 ? " ↑" + r.unpushedCount : "") + (r.openPRs > 0 ? " PR" + r.openPRs : "")
                out.push({ kind: "repo", label: r.name.toUpperCase(), sub: tag, alert: r.ciStatus === "failure", nominal: r.ciStatus === "success", repo: r })
            }
            out.push({ kind: "cmd", label: "RELOAD HYPR", sub: "COMPOSITOR", cmdId: "reload" })
            out.push({ kind: "cmd", label: "REFRESH GIT", sub: "GH POLL", cmdId: "refresh-git" })
            out.push({ kind: "cmd", label: "SYS.CFG", sub: "CUSTOMIZE", cmdId: "cfg" })
            return out.slice(0, 8)
        }
        if (m === "music") {
            const p = root.player
            return [
                { kind: "music", label: p && p.isPlaying ? "PAUSE" : "PLAY", sub: p ? (p.trackTitle || "MEDIA").slice(0, 16).toUpperCase() : "IDLE", nominal: Boolean(p && p.isPlaying), action: "toggle" },
                { kind: "music", label: "NEXT TRACK", sub: "→ SKIP", action: "next" },
                { kind: "music", label: "PREV TRACK", sub: "← BACK", action: "prev" },
                { kind: "music", label: AudioService.muted ? "UNMUTE" : "MUTE", sub: "VOL " + Math.round(AudioService.volume * 100) + "%", action: "mute" },
                { kind: "music", label: "VOL +5%", sub: "AUDIO", action: "vol-up" },
                { kind: "music", label: "VOL −5%", sub: "AUDIO", action: "vol-down" }
            ]
        }
        if (m === "wallpapers-theme") {
            const files = WallpaperService.files || []
            if (files.length === 0) return [{ kind: "cmd", label: "WALLPAPERS", sub: "OPEN FILMSTRIP", cmdId: "wall" }]
            const curIdx = Math.max(0, files.indexOf(WallpaperService.current))
            const out = []
            const max = Math.min(7, files.length)
            for (let i = 0; i < max; i++) {
                const p = files[(curIdx + i) % files.length]
                const nm = p.split("/").pop().replace(/\.[^.]+$/, "").toUpperCase()
                out.push({ kind: "wallpaper", label: nm.slice(0, 16), sub: p === WallpaperService.current ? "ACTIVE" : "APPLY + MATUGEN", nominal: p === WallpaperService.current, path: p })
            }
            out.push({ kind: "cmd", label: "FILMSTRIP", sub: "ALL WALLS", cmdId: "wall" })
            return out
        }
        if (m === "folders") {
            const out = []
            const flds = FolderService.entries || []
            for (let i = 0; i < Math.min(5, flds.length); i++) {
                const f = flds[i]
                out.push({ kind: "folder", label: f.name.toUpperCase(), sub: (f.recent || []).length + " ITEMS", path: f.expandedPath, folder: f })
            }
            const selF = flds[Math.min(root.selectedIndex, Math.max(0, flds.length - 1))]
            if (selF && selF.recent) {
                for (let j = 0; j < Math.min(3, selF.recent.length); j++) {
                    const rf = selF.recent[j]
                    out.push({ kind: "file", label: rf.name.slice(0, 16).toUpperCase(), sub: rf.isDir ? "DIR" : "RECENT", path: rf.path })
                }
            }
            return out.slice(0, 8)
        }
        return [
            { kind: "qs", label: NetworkService.wifiOn ? "WIFI ON" : "WIFI OFF", sub: NetworkService.ssid || "RADIO", nominal: NetworkService.wifiOn, action: "wifi" },
            { kind: "qs", label: NetworkService.btOn ? "BT ON" : "BT OFF", sub: "BLUETOOTH", nominal: NetworkService.btOn, action: "bt" },
            { kind: "qs", label: NotificationService.dnd ? "DND ON" : "DND OFF", sub: "ALERTS", alert: NotificationService.dnd, action: "dnd" },
            { kind: "qs", label: "WHISPER", sub: "PRESET", action: "preset:whisper-minimal" },
            { kind: "qs", label: "COCKPIT", sub: "PRESET", action: "preset:tactical-cockpit" },
            { kind: "qs", label: "HUD MAX", sub: "PRESET", action: "preset:hud-max" },
            { kind: "qs", label: "LOCK", sub: "SESSION", action: "lock" },
            { kind: "qs", label: "SYS.CFG", sub: "SETTINGS", action: "cfg" }
        ]
    }

    readonly property var selectedItem: (selectedIndex >= 0 && selectedIndex < currentItems.length) ? currentItems[selectedIndex] : null

    function executeItem(item, secondary) {
        if (!item) return
        if (item.kind === "app" && item.entry) { Ui.radialOpen = false; try { item.entry.execute() } catch (e) {}; return }
        if (item.kind === "repo" && item.repo) {
            Ui.radialOpen = false
            if (secondary) GitHubService.openInBrowser(item.repo.slug)
            else GitHubService.openRepoTerminal(item.repo.expandedPath || item.repo.path)
            return
        }
        if (item.kind === "folder" || item.kind === "file") {
            Ui.radialOpen = false
            if (secondary) FolderService.openTerminalAt(item.path)
            else FolderService.openPath(item.path)
            return
        }
        if (item.kind === "wallpaper") { WallpaperService.apply(item.path); Ui.radialOpen = false; return }
        if (item.kind === "music") {
            const p = root.player
            if (item.action === "toggle" && p) p.togglePlaying()
            else if (item.action === "next" && p) p.next()
            else if (item.action === "prev" && p) p.previous()
            else if (item.action === "mute") AudioService.toggleMute()
            else if (item.action === "vol-up") AudioService.setVolume(Math.min(1.5, AudioService.volume + 0.05))
            else if (item.action === "vol-down") AudioService.setVolume(Math.max(0, AudioService.volume - 0.05))
            return
        }
        if (item.kind === "qs") {
            if (item.action === "wifi") NetworkService.toggleWifi()
            else if (item.action === "bt") NetworkService.toggleBt()
            else if (item.action === "dnd") NotificationService.setDnd(!NotificationService.dnd)
            else if (item.action === "lock") { Ui.radialOpen = false; Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh"]) }
            else if (item.action === "cfg") { Ui.radialOpen = false; Ui.settingsOpen = true }
            else if (item.action.indexOf("preset:") === 0) { ShellState.applyPreset(item.action.slice(7)); Ui.radialOpen = false }
            return
        }
        if (item.kind === "cmd") {
            if (item.cmdId === "cfg") { Ui.radialOpen = false; Ui.settingsOpen = true }
            else if (item.cmdId === "edit") { Ui.radialOpen = false; Ui.editMode = true }
            else if (item.cmdId === "wall") { Ui.radialOpen = false; Ui.wallpaperOpen = true }
            else if (item.cmdId === "lock") { Ui.radialOpen = false; Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh"]) }
            else if (item.cmdId === "reload") { Ui.radialOpen = false; Quickshell.execDetached(["hyprctl", "reload"]) }
            else if (item.cmdId === "refresh-git") GitHubService.refresh(true)
        }
    }

    // Active quadrant separated wedges + 45° horizontal blueprint callout geometry
    readonly property var wedges: {
        const items = root.currentItems || []
        const ap = Math.max(0.01, root.apertureEased)
        const bl = Math.max(0.15, root.bloomState.eased)
        const rInner = 108 * ap
        const rOuter = (108 + 114 * bl) * ap
        if (root.searchActive) {
            return PM.buildWedges(root.cx, root.cy, rInner, rOuter, -Math.PI * 0.92, Math.PI * 0.92, items.length, 6, 146, root.hubH)
        }
        const sp = PM.quadrantSpan(root.activeQuadrant)
        return PM.buildWedges(root.cx, root.cy, rInner, rOuter, sp.start, sp.end, items.length, 6, 146, root.hubH)
    }

    Timer {
        id: animTimer
        interval: 16
        repeat: true
        running: false
        onTriggered: {
            const dt = 0.016
            const ap = PMot.stepAperture(root.apertureRaw, Ui.radialOpen, dt)
            root.apertureRaw = ap.raw
            root.apertureEased = ap.eased
            root.bloomState = PMot.stepBloom(root.bloomState, dt)
            root.wheelState = PMot.stepWheel(root.wheelState, dt)
            root.reticleState = PMot.stepReticle(root.reticleState, dt)
            hubCanvas.requestPaint()
            if (!ap.active && !root.bloomState.active && !root.wheelState.active && !root.reticleState.active && !root.needsSpectrum) {
                animTimer.stop()
            }
        }
    }

    onActiveQuadrantChanged: {
        selectedIndex = 0
        bloomState = PMot.triggerBloom()
        reticleState = PMot.snapReticle(reticleState, PM.quadrantSpan(activeQuadrant).mid)
        animTimer.start()
        hubCanvas.requestPaint()
    }
    onWedgesChanged: if (win.visible) hubCanvas.requestPaint()
    onSelectedIndexChanged: if (win.visible) hubCanvas.requestPaint()
    onActiveModeChanged: if (win.visible) hubCanvas.requestPaint()

    Connections {
        target: ShellState
        function onRadialChanged() {
            const q = Number(((ShellState.radial || {}).activeQuadrant))
            if (!isNaN(q) && q >= 0 && q < 4 && q !== root.activeQuadrant) {
                root.activeQuadrant = q
            }
            if (win.visible) hubCanvas.requestPaint()
        }
    }

    Connections {
        target: AudioService
        enabled: root.needsSpectrum
        function onSpectrumChanged() { hubCanvas.requestPaint() }
    }
    Connections {
        target: Theme
        enabled: win.visible
        function onSignalChanged() { hubCanvas.requestPaint() }
        function onBaseChanged() { hubCanvas.requestPaint() }
    }

    component Mono: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Bold
        font.letterSpacing: 0.6
    }

    PanelWindow {
        id: win
        visible: Ui.radialOpen || root.apertureRaw > 0.01
        screen: root.screenNow
        implicitWidth: root.hubW
        implicitHeight: root.hubH
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.namespace: "chameleon-radial"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Ui.radialOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        HyprlandFocusGrab {
            windows: [win]
            active: Ui.radialOpen
            onCleared: Ui.radialOpen = false
        }

        // Unmodified wheel spins active fan with OutQuint heavy friction (zero bounce)
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (e) => {
                const n = root.currentItems.length
                if (n <= 0) return
                const dir = e.angleDelta.y > 0 ? -1 : 1
                root.selectedIndex = (root.selectedIndex + dir + n) % n
                root.wheelState = PMot.kickWheel(root.wheelState, dir * 0.42)
                const wd = root.wedges[root.selectedIndex]
                if (wd) root.reticleState = PMot.snapReticle(root.reticleState, wd.mid)
                animTimer.start()
            }
        }

        // Zero-click spatial hover & click surface across the whole polar canvas
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: root.pointerInOuter ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPositionChanged: (e) => {
                const pol = PM.xyToPolar(root.cx, root.cy, e.x, e.y)
                const rCore = 80 * root.apertureEased
                const rInner = 104 * root.apertureEased
                root.pointerInOuter = pol.r >= rInner && pol.r <= 390
                if (pol.r < rCore) {
                    dwellTimer.stop(); root.pendingQuadrant = -1
                    return
                }
                if (!root.searchActive) {
                    const q = PM.quadrantAtAngle(pol.angle)
                    if (q !== root.activeQuadrant) {
                        if (root.pendingQuadrant !== q) {
                            root.pendingQuadrant = q
                            dwellTimer.restart()
                        }
                        return
                    } else {
                        dwellTimer.stop(); root.pendingQuadrant = -1
                    }
                }
                if (pol.r >= rInner) {
                    const wi = PM.wedgeAtAngle(pol.angle, root.wedges)
                    if (wi >= 0 && wi !== root.selectedIndex) {
                        root.selectedIndex = wi
                        const wd = root.wedges[wi]
                        if (wd) root.reticleState = PMot.snapReticle(root.reticleState, wd.mid)
                        animTimer.start()
                    }
                }
            }
            onClicked: (e) => {
                const pol = PM.xyToPolar(root.cx, root.cy, e.x, e.y)
                if (pol.r > 245 && !root.pointerInOuter) { Ui.radialOpen = false; return }
                if (pol.r >= 104 * root.apertureEased && root.selectedItem) {
                    root.executeItem(root.selectedItem, e.button === Qt.RightButton)
                }
            }
        }

        // Keyboard controller: 1–8 immediate execute, arrows/Tab/Ctrl+HJKL switch quadrants, Space swaps mode, letters search
        Item {
            id: keyCatcher
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: {
                if (root.query.length > 0) { root.query = ""; root.selectedIndex = 0; hubCanvas.requestPaint() }
                else Ui.radialOpen = false
            }
            Keys.onReturnPressed: root.executeItem(root.selectedItem, false)
            Keys.onEnterPressed: root.executeItem(root.selectedItem, false)
            Keys.onTabPressed: root.setQuadrant(root.activeQuadrant + 1)
            Keys.onBacktabPressed: root.setQuadrant(root.activeQuadrant - 1)
            Keys.onLeftPressed: if (!root.searchActive) root.setQuadrant(0)
            Keys.onRightPressed: if (!root.searchActive) root.setQuadrant(1)
            Keys.onDownPressed: {
                if (root.searchActive) {
                    const n = root.currentItems.length; if (n > 0) root.selectedIndex = (root.selectedIndex + 1) % n
                    hubCanvas.requestPaint()
                } else root.setQuadrant(2)
            }
            Keys.onUpPressed: {
                if (root.searchActive) {
                    const n = root.currentItems.length; if (n > 0) root.selectedIndex = (root.selectedIndex - 1 + n) % n
                    hubCanvas.requestPaint()
                } else root.setQuadrant(3)
            }
            Keys.onPressed: (e) => {
                if (e.key === Qt.Key_Backspace) {
                    if (root.query.length > 0) { root.query = root.query.slice(0, -1); root.selectedIndex = 0; hubCanvas.requestPaint(); e.accepted = true }
                    return
                }
                if ((e.modifiers & Qt.ControlModifier) && !root.searchActive) {
                    if (e.key === Qt.Key_H) { root.setQuadrant(0); e.accepted = true; return }
                    if (e.key === Qt.Key_L) { root.setQuadrant(1); e.accepted = true; return }
                    if (e.key === Qt.Key_J) { root.setQuadrant(2); e.accepted = true; return }
                    if (e.key === Qt.Key_K) { root.setQuadrant(3); e.accepted = true; return }
                }
                if (e.key === Qt.Key_Space && !root.searchActive) {
                    root.cycleQuadrantMode(root.activeQuadrant)
                    e.accepted = true
                    return
                }
                // Direct 1–8 hotkeys execute immediately without clicking!
                if (!root.searchActive && e.text >= "1" && e.text <= "8") {
                    const idx = parseInt(e.text) - 1
                    if (idx < root.currentItems.length) {
                        root.selectedIndex = idx
                        root.executeItem(root.currentItems[idx], false)
                    }
                    e.accepted = true
                    return
                }
                // Any printable letter activates live center polar fuzzy search immediately
                if (e.text && e.text.length === 1 && e.text.charCodeAt(0) >= 32 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                    root.query += e.text
                    root.selectedIndex = 0
                    hubCanvas.requestPaint()
                    e.accepted = true
                }
            }
        }

        // Precision polar canvas
        Canvas {
            id: hubCanvas
            anchors.fill: parent
            onPaint: {
                const rps = GitHubService.repos || []
                const spark = (rps.length > 0 && rps[0].commits14d) ? rps[0].commits14d : []
                const p = root.player
                const mProg = (p && p.length > 0) ? (p.position / p.length) : -1
                PP.paintRadialHub(getContext("2d"), width, height, {
                    aperture: root.apertureEased,
                    bloom: root.bloomState.eased,
                    panelOpacity: ShellState.barValue("top", "opacity") || 0.94,
                    activeQuadrant: root.activeQuadrant,
                    activeMode: root.activeMode,
                    wedges: root.wedges,
                    items: root.currentItems,
                    selectedIndex: root.selectedIndex,
                    reticleAngle: root.reticleState.angle,
                    searchActive: root.searchActive,
                    sparkValues: spark,
                    musicProgress: mProg,
                    showSpectrum: root.needsSpectrum,
                    spectrum: AudioService.spectrum || [],
                    swatches: [String(Theme.signal), String(Theme.nominal), String(Theme.text), String(Theme.muted), String(Theme.elevated)]
                }, {
                    base: String(Theme.base),
                    surface: String(Theme.surface),
                    elevated: String(Theme.elevated),
                    hairline: String(Theme.hairline),
                    text: String(Theme.text),
                    textSecondary: String(Theme.textSecondary),
                    muted: String(Theme.muted),
                    signal: String(Theme.signal),
                    nominal: String(Theme.nominal),
                    warning: String(Theme.warning)
                })
            }
        }

        // Quiet inner quadrant direction tags (opacity 0.35 inactive, signal when active; hover expands automatically!)
        Repeater {
            model: 4
            Item {
                id: qHint
                required property int index
                readonly property string slotMode: ((root.rcfg && root.rcfg.slots) || {})[root.slotKeys[index]] || "projects-github"
                readonly property bool isAct: root.activeQuadrant === index && !root.searchActive
                readonly property var pt: PM.polarToXY(root.cx, root.cy, 94 * root.apertureEased, PM.quadrantSpan(index).mid)
                visible: root.apertureEased > 0.45 && !root.searchActive
                x: Math.round(pt.x - lbl.implicitWidth / 2)
                y: Math.round(pt.y - lbl.implicitHeight / 2)
                Mono {
                    id: lbl
                    text: root.modeLabels[qHint.slotMode] || ""
                    color: qHint.isAct ? Theme.signal : Theme.muted
                    opacity: qHint.isAct ? 1.0 : 0.42
                }
            }
        }

        // Crisp Horizontal 45° Engineering Blueprint Callout Labels (zero rotated/jagged text!)
        Repeater {
            model: root.currentItems.length
            Item {
                id: callout
                required property int index
                readonly property var item: root.currentItems[index] || ({ label: "", sub: "" })
                readonly property var wd: root.wedges[index] || ({ labelX: 0, p2y: 0, labelW: 140, side: 1, mid: 0 })
                readonly property bool sel: index === root.selectedIndex
                visible: root.apertureEased > 0.5 && root.bloomState.eased > 0.45
                x: Math.round(wd.labelX)
                y: Math.round(wd.p2y - height / 2)
                width: wd.labelW
                height: 24

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    color: callout.sel
                         ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.96)
                         : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.84)
                    border.width: 1
                    border.color: callout.item.alert ? Theme.warning
                                : callout.sel ? Theme.signal
                                : Theme.hairline
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: callout.wd.side > 0 ? parent.left : undefined
                    anchors.right: callout.wd.side < 0 ? parent.right : undefined
                    spacing: 1
                    Row {
                        anchors.right: callout.wd.side < 0 ? parent.right : undefined
                        spacing: 4
                        Mono {
                            text: "[" + (callout.index + 1) + "]"
                            color: callout.sel ? Theme.signal : Theme.muted
                        }
                        Mono {
                            text: callout.item.label || ""
                            color: callout.item.alert ? Theme.warning : (callout.sel ? Theme.text : Theme.textSecondary)
                            elide: Text.ElideRight
                            width: Math.min(118, implicitWidth)
                        }
                    }
                    Mono {
                        anchors.right: callout.wd.side < 0 ? parent.right : undefined
                        text: callout.item.sub || ""
                        color: callout.item.nominal ? Theme.nominal : Theme.muted
                        font.weight: Font.Medium
                        opacity: callout.sel ? 0.95 : 0.65
                        elide: Text.ElideRight
                        width: Math.min(138, implicitWidth)
                    }
                }

                MouseArea {
                    anchors.fill: parent; anchors.margins: -4; hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: {
                        root.selectedIndex = callout.index
                        root.pointerInOuter = true
                        root.reticleState = PMot.snapReticle(root.reticleState, callout.wd.mid)
                        animTimer.start()
                    }
                    onClicked: (e) => root.executeItem(callout.item, e.button === Qt.RightButton)
                }
            }
        }

        // Crisp Center Hub Readout (active item title + sub + quick swap badge)
        Item {
            visible: root.apertureEased > 0.35
            anchors.centerIn: parent
            width: 144; height: 144

            Column {
                anchors.centerIn: parent
                width: parent.width - 14
                spacing: 3
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 5
                    Mono {
                        text: root.searchActive ? "SEARCH" : ("Q" + (root.activeQuadrant + 1) + " // " + (root.modeLabels[root.activeMode] || ""))
                        color: Theme.signal
                    }
                    Mono {
                        visible: !root.searchActive
                        text: "⇄"
                        color: Theme.muted
                        MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleQuadrantMode(root.activeQuadrant) }
                    }
                }
                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    width: parent.width
                    elide: Text.ElideRight
                    font.pixelSize: Theme.sizeMd
                    text: root.searchActive ? (root.query.toUpperCase() + "_")
                        : (root.selectedItem ? root.selectedItem.label : "IDLE")
                    color: Theme.text
                }
                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    width: parent.width
                    elide: Text.ElideRight
                    font.weight: Font.Medium
                    text: root.searchActive ? (root.currentItems.length + " MATCHES · ⏎")
                        : (root.selectedItem ? root.selectedItem.sub : "HOVER / 1–8 / TYPE")
                    color: (root.selectedItem && root.selectedItem.nominal) ? Theme.nominal : Theme.muted
                }
                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Ui.radialHold ? "RELEASE TO RUN" : "SPACE ⇄ · 1–8 · TYPE"
                    color: Theme.muted
                    opacity: 0.55
                    font.weight: Font.Medium
                }
            }
        }
    }
}
