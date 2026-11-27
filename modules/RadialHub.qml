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

// RadialHub (CHAM-19 Overhaul) — Precision Hardware Spatial Instrument.
//   • Full-screen 0.34 dim scrim + r=250px matte carbon backing disc (zero text bleed over windows)
//   • Dynamic 170° active quadrant expansion vs 3 compact ~63° inactive tabs (double hit area, unclipped labels)
//   • Purpose-built quadrant visuals:
//       - Q1 GIT//REPOS: Repo cards (+dirty/↑ahead/PR/CI dot) + PULL / TERM / GITHUB / REFRESH / RELOAD
//       - Q2 QUICK//SYS: Interactive curved VOL & BRI arc drag-sliders + Wi-Fi/BT/DND/HYPR LAYOUT/Lock
//       - Q3 MEDIA//MPRIS: Circular album art in center core + progress ring + live cava radial bars + big controls
//       - Q4 WALL//THEME: Live wallpaper thumbnails along curved fan + 5 live Matugen extracted color dots
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property var rcfg: ShellState.radial || ShellState.defaultRadial
    readonly property var slotKeys: ["leftFan", "rightActions", "bottomArcs", "bottomRightGraph"]
    readonly property var allModes: ["projects-github", "quick-settings", "music", "wallpapers-theme", "folders"]
    readonly property var modeLabels: ({
        "projects-github": "GIT",
        "music": "MEDIA",
        "wallpapers-theme": "WALL",
        "folders": "DIRS",
        "quick-settings": "QUICK"
    })

    readonly property real hubW: 980
    readonly property real hubH: 640
    readonly property real cx: hubW * 0.5
    readonly property real cy: hubH * 0.5

    property int activeQuadrant: Number(rcfg.activeQuadrant) || 0
    property int pendingQuadrant: -1
    property int selectedIndex: 0
    property bool pointerInOuter: false
    property string draggingSlider: ""      // "" | "vol" | "bri"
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
    readonly property var dynamicSpans: PM.dynamicQuadrantSpans(activeQuadrant)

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
            root.draggingSlider = ""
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
        draggingSlider = ""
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
                { id: "hypr", label: "HYPR ENGINE", sub: "LAYOUTS & FX" },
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
            return hits.slice(0, 6)
        }

        const m = root.activeMode
        if (m === "projects-github") {
            const out = []
            const rps = GitHubService.repos || []
            for (let i = 0; i < Math.min(3, rps.length); i++) {
                const r = rps[i]
                const tag = (r.branch || "main") + (r.dirtyCount > 0 ? " ~" + r.dirtyCount : " CLEAN") + (r.unpushedCount > 0 ? " ↑" + r.unpushedCount : "") + (r.openPRs > 0 ? " PR:" + r.openPRs : "")
                out.push({ kind: "repo", label: r.name.toUpperCase(), sub: tag, ciStatus: r.ciStatus || "success", alert: r.ciStatus === "failure", nominal: r.ciStatus === "success", repo: r })
            }
            const primaryRepo = rps.length > 0 ? rps[0] : null
            if (primaryRepo) {
                out.push({ kind: "cmd", label: "GIT PULL", sub: primaryRepo.name.toUpperCase(), cmdId: "git-pull", repo: primaryRepo })
                out.push({ kind: "cmd", label: "GITHUB WEB", sub: primaryRepo.slug || "BROWSER", cmdId: "git-web", repo: primaryRepo })
            }
            out.push({ kind: "cmd", label: "REFRESH GIT", sub: "POLL REPOS", cmdId: "refresh-git" })
            out.push({ kind: "cmd", label: "RELOAD HYPR", sub: "COMPOSITOR", cmdId: "reload" })
            return out.slice(0, 6)
        }
        if (m === "music") {
            const p = root.player
            return [
                { kind: "music", glyph: "⏮", label: "PREV TRACK", sub: "SKIP BACK", action: "prev" },
                { kind: "music", glyph: p && p.isPlaying ? "⏸" : "▶", label: p && p.isPlaying ? "PAUSE" : "PLAY", sub: p ? (p.trackArtist || p.trackTitle || "MEDIA").slice(0, 18).toUpperCase() : "NO PLAYER", nominal: Boolean(p && p.isPlaying), action: "toggle" },
                { kind: "music", glyph: "⏭", label: "NEXT TRACK", sub: "SKIP AHEAD", action: "next" },
                { kind: "music", glyph: AudioService.muted ? "🔇" : "🔊", label: AudioService.muted ? "UNMUTE" : "MUTE AUDIO", sub: "VOL " + Math.round(AudioService.volume * 100) + "%", alert: AudioService.muted, action: "mute" },
                { kind: "music", glyph: "＋", label: "VOLUME +5%", sub: "AUDIO SINK", action: "vol-up" },
                { kind: "music", glyph: "－", label: "VOLUME −5%", sub: "AUDIO SINK", action: "vol-down" }
            ]
        }
        if (m === "wallpapers-theme") {
            const files = WallpaperService.files || []
            if (files.length === 0) return [{ kind: "cmd", label: "WALLPAPERS", sub: "OPEN FILMSTRIP", cmdId: "wall" }]
            const curIdx = Math.max(0, files.indexOf(WallpaperService.current))
            const out = []
            const max = Math.min(5, files.length)
            for (let i = 0; i < max; i++) {
                const p = files[(curIdx + i) % files.length]
                const nm = p.split("/").pop().replace(/\.[^.]+$/, "").toUpperCase()
                out.push({ kind: "wallpaper", label: nm.slice(0, 18), sub: p === WallpaperService.current ? "ACTIVE WALL" : "APPLY + MATUGEN", nominal: p === WallpaperService.current, path: p })
            }
            out.push({ kind: "cmd", label: "ALL WALLS", sub: "OPEN FILMSTRIP", cmdId: "wall" })
            return out
        }
        if (m === "folders") {
            const out = []
            const flds = FolderService.entries || []
            for (let i = 0; i < Math.min(4, flds.length); i++) {
                const f = flds[i]
                out.push({ kind: "folder", label: f.name.toUpperCase(), sub: (f.recent || []).length + " ITEMS", path: f.expandedPath, folder: f })
            }
            const selF = flds[Math.min(root.selectedIndex, Math.max(0, flds.length - 1))]
            if (selF && selF.recent) {
                for (let j = 0; j < Math.min(2, selF.recent.length); j++) {
                    const rf = selF.recent[j]
                    out.push({ kind: "file", label: rf.name.slice(0, 18).toUpperCase(), sub: rf.isDir ? "DIR" : "RECENT", path: rf.path })
                }
            }
            return out.slice(0, 6)
        }
        const layTag = Hypr.currentLayout === "scrolling" ? ("SCROLL // " + Hypr.columnWidth.toFixed(2)) : Hypr.currentLayout.toUpperCase()
        return [
            { kind: "qs", glyph: "◈", label: NetworkService.wifiOn ? "WIFI ON" : "WIFI OFF", sub: NetworkService.ssid || "WIRELESS", nominal: NetworkService.wifiOn, action: "wifi" },
            { kind: "qs", glyph: "ᛒ", label: NetworkService.btOn ? "BT ON" : "BT OFF", sub: "BLUETOOTH", nominal: NetworkService.btOn, action: "bt" },
            { kind: "qs", glyph: "⊘", label: NotificationService.dnd ? "DND ON" : "DND OFF", sub: "NOTIFICATIONS", alert: NotificationService.dnd, action: "dnd" },
            { kind: "qs", glyph: "⊞", label: "LAYOUT: " + (Hypr.currentLayout === "scrolling" ? "SCROLL" : Hypr.currentLayout.toUpperCase()), sub: layTag, nominal: Hypr.currentLayout === "scrolling", action: "cycle-layout" },
            { kind: "qs", glyph: "⚙", label: "HYPR ENGINE", sub: "OPEN HYPR TAB", action: "hypr" },
            { kind: "qs", glyph: "⏻", label: "LOCK SESSION", sub: "HYPRLOCK", action: "lock" }
        ]
    }

    readonly property var selectedItem: (selectedIndex >= 0 && selectedIndex < currentItems.length) ? currentItems[selectedIndex] : null

    onSelectedItemChanged: {
        if (Ui.radialOpen && selectedItem && selectedItem.kind === "wallpaper" && selectedItem.path) {
            WallpaperService.requestSwatch(selectedItem.path)
        }
    }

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
            else if (item.action === "vol-up") AudioService.setVolume(Math.min(1.0, AudioService.volume + 0.05))
            else if (item.action === "vol-down") AudioService.setVolume(Math.max(0, AudioService.volume - 0.05))
            return
        }
        if (item.kind === "qs") {
            if (item.action === "wifi") NetworkService.setWifi(!NetworkService.wifiOn)
            else if (item.action === "bt") NetworkService.setBt(!NetworkService.btOn)
            else if (item.action === "dnd") NotificationService.setDnd(!NotificationService.dnd)
            else if (item.action === "cycle-layout") Hypr.cycleLayout()
            else if (item.action === "hypr") { Ui.radialOpen = false; Ui.settingsTab = "hypr"; Ui.settingsOpen = true }
            else if (item.action === "lock") { Ui.radialOpen = false; Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh"]) }
            else if (item.action === "cfg") { Ui.radialOpen = false; Ui.settingsOpen = true }
            return
        }
        if (item.kind === "cmd") {
            if (item.cmdId === "cfg") { Ui.radialOpen = false; Ui.settingsOpen = true }
            else if (item.cmdId === "hypr") { Ui.radialOpen = false; Ui.settingsTab = "hypr"; Ui.settingsOpen = true }
            else if (item.cmdId === "edit") { Ui.radialOpen = false; Ui.editMode = true }
            else if (item.cmdId === "wall") { Ui.radialOpen = false; Ui.wallpaperOpen = true }
            else if (item.cmdId === "lock") { Ui.radialOpen = false; Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh"]) }
            else if (item.cmdId === "reload") { Ui.radialOpen = false; Quickshell.execDetached(["hyprctl", "reload"]) }
            else if (item.cmdId === "refresh-git") GitHubService.refresh(true)
            else if (item.cmdId === "git-pull" && item.repo) {
                const p = item.repo.expandedPath || item.repo.path
                if (p) Quickshell.execDetached(["git", "-C", p, "pull"])
                GitHubService.refresh(true)
            } else if (item.cmdId === "git-web" && item.repo && item.repo.slug) {
                Ui.radialOpen = false
                GitHubService.openInBrowser(item.repo.slug)
            }
        }
    }

    // Active quadrant separated wedges spanning the full 170° expanded arc
    readonly property var wedges: {
        const items = root.currentItems || []
        const ap = Math.max(0.01, root.apertureEased)
        const bl = Math.max(0.15, root.bloomState.eased)
        const rInner = 122 * ap
        const rOuter = (122 + 114 * bl) * ap
        if (root.searchActive) {
            return PM.buildWedges(root.cx, root.cy, rInner, rOuter, -Math.PI * 0.92, Math.PI * 0.92, items.length, 6, 174, root.hubH, root.hubW)
        }
        const sp = root.dynamicSpans[root.activeQuadrant]
        return PM.buildWedges(root.cx, root.cy, rInner, rOuter, sp.start, sp.end, items.length, 6, 174, root.hubH, root.hubW)
    }

    function applyArcSliderAt(angleRad, forceWhich) {
        const sp = root.dynamicSpans[root.activeQuadrant]
        const a0 = sp.start + 0.09, a1 = sp.end - 0.09, aMid = (a0 + a1) * 0.5, gap = 0.07
        const vVal = PM.arcSliderValue(angleRad, a0, aMid - gap)
        const bVal = PM.arcSliderValue(angleRad, aMid + gap, a1)
        const which = forceWhich || (vVal >= 0 ? "vol" : (bVal >= 0 ? "bri" : ""))
        if (which === "vol" && vVal >= 0) {
            AudioService.setVolume(vVal)
            hubCanvas.requestPaint()
            return "vol"
        }
        if (which === "bri" && bVal >= 0) {
            BrightnessService.set(Math.max(0.02, bVal))
            hubCanvas.requestPaint()
            return "bri"
        }
        return ""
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
            if (!isNaN(q) && q >= 0 && q < 4 && q !== root.activeQuadrant) root.activeQuadrant = q
            if (win.visible) hubCanvas.requestPaint()
        }
    }
    Connections { target: AudioService; enabled: win.visible; function onVolumeChanged() { hubCanvas.requestPaint() } function onMutedChanged() { hubCanvas.requestPaint() } }
    Connections { target: BrightnessService; enabled: win.visible; function onBrightnessChanged() { hubCanvas.requestPaint() } }
    Connections { target: WallpaperService; enabled: win.visible; function onSwatchChanged() { hubCanvas.requestPaint() } }
    Connections { target: AudioService; enabled: root.needsSpectrum; function onSpectrumChanged() { hubCanvas.requestPaint() } }
    Connections { target: Theme; enabled: win.visible; function onSignalChanged() { hubCanvas.requestPaint() } function onBaseChanged() { hubCanvas.requestPaint() } }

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
        anchors { top: true; bottom: true; left: true; right: true }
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

        // Full-screen subtle 0.34 dark backdrop dim so the instrument pops cleanly over any terminal/editor
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.36 * root.apertureEased)
            MouseArea {
                anchors.fill: parent
                onClicked: Ui.radialOpen = false
            }
        }

        // Centered 980×640 polar instrument stage
        Item {
            id: stage
            width: root.hubW
            height: root.hubH
            anchors.centerIn: parent

            // Unmodified wheel spins active fan with OutQuint heavy friction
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

            // Spatial hover, curved arc slider dragging & click surface
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: (root.pointerInOuter || root.draggingSlider !== "") ? Qt.PointingHandCursor : Qt.ArrowCursor

                onPressed: (e) => {
                    if (e.button !== Qt.LeftButton) return
                    const pol = PM.xyToPolar(root.cx, root.cy, e.x, e.y)
                    const rCore = 80 * root.apertureEased
                    const rInner = 122 * root.apertureEased
                    if (!root.searchActive && root.activeMode === "quick-settings" && pol.r >= rCore + 2 && pol.r <= rInner - 2) {
                        const hit = root.applyArcSliderAt(pol.angle, "")
                        if (hit) { root.draggingSlider = hit; return }
                    }
                }
                onReleased: { root.draggingSlider = "" }

                onPositionChanged: (e) => {
                    const pol = PM.xyToPolar(root.cx, root.cy, e.x, e.y)
                    if (root.draggingSlider !== "") {
                        root.applyArcSliderAt(pol.angle, root.draggingSlider)
                        return
                    }
                    const rCore = 80 * root.apertureEased
                    const rInner = 120 * root.apertureEased
                    root.pointerInOuter = pol.r >= rInner && pol.r <= 252
                    if (pol.r < rCore) {
                        dwellTimer.stop(); root.pendingQuadrant = -1
                        return
                    }
                    if (!root.searchActive) {
                        const q = PM.dynamicQuadrantAtAngle(pol.angle, root.activeQuadrant)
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
                    if (root.draggingSlider !== "") return
                    const pol = PM.xyToPolar(root.cx, root.cy, e.x, e.y)
                    if (pol.r > 258 && !root.pointerInOuter) { Ui.radialOpen = false; return }
                    if (pol.r >= 120 * root.apertureEased && root.selectedItem) {
                        root.executeItem(root.selectedItem, e.button === Qt.RightButton)
                    }
                }
            }

            // Keyboard controller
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
                    if (!root.searchActive && e.text >= "1" && e.text <= "8") {
                        const idx = parseInt(e.text) - 1
                        if (idx < root.currentItems.length) {
                            root.selectedIndex = idx
                            root.executeItem(root.currentItems[idx], false)
                        }
                        e.accepted = true
                        return
                    }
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
                    const mProg = (p && p.length > 0) ? (p.position / p.length) : 0
                    const liveSw = (WallpaperService.swatch && WallpaperService.swatch.length > 0)
                        ? WallpaperService.swatch
                        : [String(Theme.signal), String(Theme.nominal), String(Theme.warning), String(Theme.text), String(Theme.elevated)]
                    PP.paintRadialHub(getContext("2d"), width, height, {
                        aperture: root.apertureEased,
                        bloom: root.bloomState.eased,
                        activeQuadrant: root.activeQuadrant,
                        activeMode: root.activeMode,
                        wedges: root.wedges,
                        items: root.currentItems,
                        selectedIndex: root.selectedIndex,
                        reticleAngle: root.reticleState.angle,
                        searchActive: root.searchActive,
                        sparkValues: spark,
                        volume: AudioService.volume,
                        muted: AudioService.muted,
                        brightness: BrightnessService.brightness,
                        musicProgress: mProg,
                        showSpectrum: root.needsSpectrum,
                        spectrum: AudioService.spectrum || [],
                        swatches: liveSw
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

            // Compact inactive quadrant tab tags (3 × ~63° tabs; active quadrant uses the full 170° track!)
            Repeater {
                model: 4
                Item {
                    id: qHint
                    required property int index
                    readonly property string slotMode: ((root.rcfg && root.rcfg.slots) || {})[root.slotKeys[index]] || "projects-github"
                    readonly property bool isAct: root.activeQuadrant === index && !root.searchActive
                    readonly property var sp: root.dynamicSpans[index]
                    readonly property var pt: PM.polarToXY(root.cx, root.cy, 101 * root.apertureEased, sp.mid)
                    visible: root.apertureEased > 0.45 && !root.searchActive && !isAct
                    x: Math.round(pt.x - lbl.implicitWidth / 2)
                    y: Math.round(pt.y - lbl.implicitHeight / 2)
                    Mono {
                        id: lbl
                        text: root.modeLabels[qHint.slotMode] || ""
                        color: Theme.textSecondary
                        opacity: 0.72
                    }
                }
            }

            // Quick-Settings Arc Slider Readout Tags (VOL% & BRI%)
            Item {
                visible: root.apertureEased > 0.5 && !root.searchActive && root.activeMode === "quick-settings"
                readonly property var sp: root.dynamicSpans[root.activeQuadrant]
                readonly property real a0: sp.start + 0.09
                readonly property real a1: sp.end - 0.09
                readonly property real aMid: (a0 + a1) * 0.5
                readonly property var pVol: PM.polarToXY(root.cx, root.cy, 100 * root.apertureEased, (a0 + aMid - 0.07) * 0.5)
                readonly property var pBri: PM.polarToXY(root.cx, root.cy, 100 * root.apertureEased, (aMid + 0.07 + a1) * 0.5)
                Rectangle {
                    x: Math.round(parent.pVol.x - width / 2); y: Math.round(parent.pVol.y - height / 2)
                    width: vTxt.implicitWidth + 8; height: 15
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92); border.width: 1; border.color: AudioService.muted ? Theme.warning : Theme.signal
                    Mono { id: vTxt; anchors.centerIn: parent; text: "VOL " + Math.round(AudioService.volume * 100) + "%"; color: AudioService.muted ? Theme.warning : Theme.text; font.pixelSize: Theme.sizeXs - 1 }
                }
                Rectangle {
                    x: Math.round(parent.pBri.x - width / 2); y: Math.round(parent.pBri.y - height / 2)
                    width: bTxt.implicitWidth + 8; height: 15
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92); border.width: 1; border.color: Theme.nominal
                    Mono { id: bTxt; anchors.centerIn: parent; text: "BRI " + Math.round(BrightnessService.brightness * 100) + "%"; color: Theme.text; font.pixelSize: Theme.sizeXs - 1 }
                }
            }

            // Inside-Wedge Purpose-Built Content: Wallpaper Thumbnails (Q4) OR Large Icon Glyphs (Q2/Q3)
            Repeater {
                model: root.currentItems.length
                Item {
                    id: wVisual
                    required property int index
                    readonly property var item: root.currentItems[index] || ({})
                    readonly property var wd: root.wedges[index] || ({ midX: 0, midY: 0, mid: 0 })
                    readonly property bool sel: index === root.selectedIndex
                    visible: root.apertureEased > 0.55 && root.bloomState.eased > 0.55
                    x: Math.round(wd.midX - width / 2)
                    y: Math.round(wd.midY - height / 2)
                    width: item.kind === "wallpaper" ? 68 : 34
                    height: item.kind === "wallpaper" ? 42 : 26

                    // Wallpaper live thumbnail card inside the curved wedge
                    Rectangle {
                        visible: wVisual.item.kind === "wallpaper" && Boolean(wVisual.item.path)
                        anchors.fill: parent
                        color: Theme.surface
                        border.width: wVisual.sel ? 2 : 1
                        border.color: wVisual.sel ? Theme.signal : (wVisual.item.nominal ? Theme.nominal : Theme.hairline)
                        clip: true
                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: wVisual.item.kind === "wallpaper" && wVisual.item.path ? ("file://" + wVisual.item.path) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 140
                            sourceSize.height: 88
                        }
                        Rectangle {
                            visible: wVisual.item.nominal === true
                            anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 2
                            width: 6; height: 6; radius: 3; color: Theme.nominal
                        }
                    }

                    // Crisp centered glyph for Media & Quick-Settings wedges
                    Mono {
                        visible: Boolean(wVisual.item.glyph) && wVisual.item.kind !== "wallpaper"
                        anchors.centerIn: parent
                        text: wVisual.item.glyph || ""
                        font.pixelSize: wVisual.item.kind === "music" ? 18 : 14
                        color: wVisual.sel ? Theme.signal : (wVisual.item.nominal ? Theme.nominal : Theme.text)
                    }
                }
            }

            // Crisp Non-Overlapping Horizontal Blueprint Callout Pills ([1]–[6])
            Repeater {
                model: root.currentItems.length
                Item {
                    id: callout
                    required property int index
                    readonly property var item: root.currentItems[index] || ({ label: "", sub: "" })
                    readonly property var wd: root.wedges[index] || ({ labelX: 0, p2y: 0, labelW: 174, side: 1, mid: 0 })
                    readonly property bool sel: index === root.selectedIndex
                    visible: root.apertureEased > 0.5 && root.bloomState.eased > 0.45
                    x: Math.round(wd.labelX)
                    y: Math.round(wd.p2y - height / 2)
                    width: wd.labelW
                    height: 30

                    Rectangle {
                        anchors.fill: parent
                        color: callout.sel
                             ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.98)
                             : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.93)
                        border.width: 1
                        border.color: callout.item.alert ? Theme.warning
                                    : callout.sel ? Theme.signal
                                    : Theme.hairline
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left; anchors.leftMargin: 8
                        anchors.right: parent.right; anchors.rightMargin: 8
                        spacing: 1
                        Row {
                            anchors.left: callout.wd.side > 0 ? parent.left : undefined
                            anchors.right: callout.wd.side < 0 ? parent.right : undefined
                            spacing: 5
                            Mono {
                                text: "[" + (callout.index + 1) + "]"
                                color: callout.sel ? Theme.signal : Theme.muted
                            }
                            Mono {
                                text: callout.item.label || ""
                                color: callout.item.alert ? Theme.warning : (callout.sel ? Theme.text : Theme.textSecondary)
                                elide: Text.ElideRight
                                width: Math.min(134, implicitWidth)
                            }
                        }
                        Mono {
                            width: parent.width
                            horizontalAlignment: callout.wd.side < 0 ? Text.AlignRight : Text.AlignLeft
                            text: callout.item.sub || ""
                            color: callout.item.nominal ? Theme.nominal : Theme.muted
                            font.weight: Font.Medium
                            opacity: callout.sel ? 0.95 : 0.72
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent; anchors.margins: -3; hoverEnabled: true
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

            // Center Hub Core (Circular Album Art in MEDIA mode + Crisp Telemetry Readout)
            Item {
                visible: root.apertureEased > 0.35
                anchors.centerIn: parent
                width: Math.round(154 * root.apertureEased)
                height: Math.round(154 * root.apertureEased)

                // Circular album art in center core when MEDIA quadrant is active
                Rectangle {
                    visible: !root.searchActive && root.activeMode === "music" && root.player !== null && Boolean(root.player.trackArtUrl)
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: width * 0.5
                    color: Theme.base
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: (root.player && root.player.trackArtUrl) ? root.player.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // Dark carbon scrim over album art so track label remains crisp & legible
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.56)
                    }
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 16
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
                            : (root.activeMode === "music" && root.player ? (root.player.trackTitle || "MEDIA").toUpperCase()
                            : (root.selectedItem ? root.selectedItem.label : "IDLE"))
                        color: Theme.text
                    }
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter
                        width: parent.width
                        elide: Text.ElideRight
                        font.weight: Font.Medium
                        text: root.searchActive ? (root.currentItems.length + " MATCHES · ⏎")
                            : (root.activeMode === "music" && root.player ? (root.player.trackArtist || "MPRIS").toUpperCase()
                            : (root.selectedItem ? root.selectedItem.sub : "HOVER · 1–6 · TYPE"))
                        color: (root.selectedItem && root.selectedItem.nominal) ? Theme.nominal : Theme.muted
                    }
                    Mono {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Ui.radialHold ? "RELEASE TO RUN" : "SPACE ⇄ · 1–6 · TYPE"
                        color: Theme.muted
                        opacity: 0.65
                        font.weight: Font.Medium
                    }
                }
            }
        }
    }
}
