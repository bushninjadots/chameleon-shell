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

// RadialHub — Interchangeable 4-quadrant tactical polar hub + integrated fuzzy search.
// Toggle: `qs ipc -p ~/.config/quickshell/chameleon call cfg toggleRadialHub` (or `chameleon radial`).
// Never binds Super+Scroll (preserves Hyprland workspace switching).
// Scroll = OutQuint heavy angular inertia; keys 1–4 = switch quadrant; type anywhere = center fuzzy search.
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
        "projects-github": "GIT // REPOS",
        "music": "MPRIS // AUDIO",
        "wallpapers-theme": "WALL // MATUGEN",
        "folders": "PIN // FOLDERS",
        "quick-settings": "SYS // QUICK"
    })

    property int activeQuadrant: Number(rcfg.activeQuadrant) || 0
    property int selectedIndex: 0
    property string query: ""
    property var launcherUsage: ({})

    // Polar animation states (driven ONLY while animTimer runs — zero idle GPU burn)
    property real apertureRaw: 0
    property real apertureEased: 0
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
    readonly property bool needsSpectrum: Ui.radialOpen && (activeMode === "music" || Object.values((rcfg && rcfg.slots) || {}).indexOf("music") !== -1) && player !== null && player.isPlaying

    // Share state/launcher.json frecency with Launcher.qml
    FileView {
        id: usageFile
        path: Quickshell.shellDir + "/state/launcher.json"
        printErrors: false
        onLoaded: { try { const p = JSON.parse(text()); if (p && typeof p === "object") root.launcherUsage = p } catch (e) {} }
    }

    // Strict service refcounting on open/close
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
            if (Ui.radialOpen) {
                root.query = ""
                root.selectedIndex = 0
                root.reticleState = PMot.snapReticle(root.reticleState, PM.quadrantSpan(root.activeQuadrant).mid)
                animTimer.start()
                keyCatcher.forceActiveFocus()
            } else {
                animTimer.start()
            }
        }
    }

    function setQuadrant(q) {
        const next = ((q % 4) + 4) % 4
        activeQuadrant = next
        selectedIndex = 0
        ShellState.set("radial", "activeQuadrant", next)
        reticleState = PMot.snapReticle(reticleState, PM.quadrantSpan(next).mid)
        animTimer.start()
        hubCanvas.requestPaint()
    }

    function cycleQuadrantMode(q) {
        const slotKey = slotKeys[q]
        const cur = ((rcfg && rcfg.slots) || {})[slotKey] || "projects-github"
        const idx = allModes.indexOf(cur)
        const nextMode = allModes[(idx + 1) % allModes.length]
        ShellState.set("radial", "slots." + slotKey, nextMode)
        selectedIndex = 0
        hubCanvas.requestPaint()
    }

    // ── Active quadrant items (or live fuzzy search results when typing) ─────────────────────────
    function fuzzyScore(q, text) {
        const a = q.toLowerCase(), b = String(text || "").toLowerCase()
        if (!a) return 1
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
        // 1. Live fuzzy search across DesktopEntries, pinned folders, git repos, and shell commands
        if (root.searchActive) {
            const q = root.query.trim()
            const hits = []
            const apps = DesktopEntries.applications.values || []
            for (let i = 0; i < apps.length; i++) {
                const app = apps[i]
                if (!app || app.noDisplay) continue
                const s = Math.max(fuzzyScore(q, app.name), fuzzyScore(q, app.genericName))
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
                { id: "cfg", label: "SYS.CFG // SETTINGS", sub: "CMD" },
                { id: "edit", label: "LIVE BAR EDITOR", sub: "CMD" },
                { id: "wall", label: "WALLPAPER SWITCHER", sub: "CMD" },
                { id: "lock", label: "LOCK SCREEN", sub: "CMD" },
                { id: "reload", label: "RELOAD HYPRLAND", sub: "CMD" }
            ]
            for (let i = 0; i < cmds.length; i++) {
                const s = fuzzyScore(q, cmds[i].label)
                if (s > 0) hits.push({ kind: "cmd", label: cmds[i].label, sub: "CMD", score: s + 10, cmdId: cmds[i].id })
            }
            hits.sort((a, b) => b.score - a.score)
            return hits.slice(0, 8)
        }

        // 2. Active quadrant items
        const m = root.activeMode
        if (m === "projects-github") {
            const out = []
            const rps = GitHubService.repos || []
            for (let i = 0; i < rps.length; i++) {
                const r = rps[i]
                const tag = (r.branch || "main") + (r.dirtyCount > 0 ? " *" + r.dirtyCount : "") + (r.unpushedCount > 0 ? " ↑" + r.unpushedCount : "")
                out.push({ kind: "repo", label: r.name.toUpperCase(), sub: tag, badge: r.ciStatus === "failure" ? "!" : (r.openPRs > 0 ? "PR" + r.openPRs : "OK"), alert: r.ciStatus === "failure", nominal: r.ciStatus === "success", repo: r })
            }
            out.push({ kind: "cmd", label: "RELOAD HYPR", sub: "COMPOSITOR", cmdId: "reload" })
            out.push({ kind: "cmd", label: "REFRESH GIT", sub: "POLL GH", cmdId: "refresh-git" })
            out.push({ kind: "cmd", label: "SYS.CFG", sub: "CUSTOMIZE", cmdId: "cfg" })
            return out
        }
        if (m === "music") {
            const p = root.player
            return [
                { kind: "music", label: p && p.isPlaying ? "PAUSE" : "PLAY", sub: p ? (p.trackTitle || "MEDIA").slice(0, 14).toUpperCase() : "IDLE", nominal: Boolean(p && p.isPlaying), action: "toggle" },
                { kind: "music", label: "NEXT", sub: "TRACK →", action: "next" },
                { kind: "music", label: "PREV", sub: "← TRACK", action: "prev" },
                { kind: "music", label: AudioService.muted ? "UNMUTE" : "MUTE", sub: "VOL " + Math.round(AudioService.volume * 100) + "%", action: "mute" },
                { kind: "music", label: "VOL +5%", sub: "AUDIO", action: "vol-up" },
                { kind: "music", label: "VOL −5%", sub: "AUDIO", action: "vol-down" }
            ]
        }
        if (m === "wallpapers-theme") {
            const files = WallpaperService.files || []
            if (files.length === 0) return [{ kind: "cmd", label: "OPEN WALLPAPERS", sub: "SWITCHER", cmdId: "wall" }]
            const curIdx = Math.max(0, files.indexOf(WallpaperService.current))
            const out = []
            const max = Math.min(8, files.length)
            for (let i = 0; i < max; i++) {
                const p = files[(curIdx + i) % files.length]
                const nm = p.split("/").pop().replace(/\.[^.]+$/, "").toUpperCase()
                out.push({ kind: "wallpaper", label: nm.slice(0, 14), sub: p === WallpaperService.current ? "ACTIVE" : "APPLY", nominal: p === WallpaperService.current, path: p })
            }
            return out
        }
        if (m === "folders") {
            const out = []
            const flds = FolderService.entries || []
            for (let i = 0; i < flds.length; i++) {
                const f = flds[i]
                out.push({ kind: "folder", label: f.name.toUpperCase(), sub: (f.recent || []).length + " ITEMS", path: f.expandedPath, folder: f })
            }
            const selF = flds[Math.min(root.selectedIndex, Math.max(0, flds.length - 1))]
            if (selF && selF.recent) {
                for (let j = 0; j < Math.min(4, selF.recent.length); j++) {
                    const rf = selF.recent[j]
                    out.push({ kind: "file", label: rf.name.slice(0, 14).toUpperCase(), sub: rf.isDir ? "DIR" : "FILE", path: rf.path })
                }
            }
            return out
        }
        // quick-settings
        return [
            { kind: "qs", label: NetworkService.wifiOn ? "WIFI // ON" : "WIFI // OFF", sub: NetworkService.ssid || "RADIO", nominal: NetworkService.wifiOn, action: "wifi" },
            { kind: "qs", label: NetworkService.btOn ? "BT // ON" : "BT // OFF", sub: "BLUETOOTH", nominal: NetworkService.btOn, action: "bt" },
            { kind: "qs", label: NotificationService.dnd ? "DND // ON" : "DND // OFF", sub: "ALERTS", alert: NotificationService.dnd, action: "dnd" },
            { kind: "qs", label: "WHISPER", sub: "PRESET", action: "preset:whisper-minimal" },
            { kind: "qs", label: "COCKPIT", sub: "PRESET", action: "preset:tactical-cockpit" },
            { kind: "qs", label: "HUD MAX", sub: "PRESET", action: "preset:hud-max" },
            { kind: "qs", label: "LOCK", sub: "SESSION", action: "lock" },
            { kind: "qs", label: "SYS.CFG", sub: "SETTINGS", action: "cfg" }
        ]
    }

    function executeItem(item, secondary) {
        if (!item) return
        if (item.kind === "app" && item.entry) {
            Ui.radialOpen = false
            try { item.entry.execute() } catch (e) {}
            return
        }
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
        if (item.kind === "wallpaper") {
            WallpaperService.apply(item.path)
            return
        }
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
            else if (item.action.indexOf("preset:") === 0) ShellState.applyPreset(item.action.slice(7))
            return
        }
        if (item.kind === "cmd") {
            if (item.cmdId === "cfg") { Ui.radialOpen = false; Ui.settingsOpen = true }
            else if (item.cmdId === "edit") { Ui.radialOpen = false; Ui.editMode = true }
            else if (item.cmdId === "wall") { Ui.radialOpen = false; Ui.wallpaperOpen = true }
            else if (item.cmdId === "lock") { Ui.radialOpen = false; Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh"]) }
            else if (item.cmdId === "reload") Quickshell.execDetached(["hyprctl", "reload"])
            else if (item.cmdId === "refresh-git") GitHubService.refresh(true)
        }
    }

    // ── Spoke geometry for current items ──
    readonly property var spokeNodes: {
        const items = root.currentItems || []
        const n = items.length
        const ap = Math.max(0.01, root.apertureEased)
        const cx = 330, cy = 270
        if (root.searchActive) {
            return PM.spokePositions(cx, cy, 74 * ap, 186 * ap, -Math.PI * 0.85, Math.PI * 0.85, n)
        }
        const sp = PM.quadrantSpan(root.activeQuadrant)
        const pad = 0.14
        return PM.spokePositions(cx, cy, 74 * ap, 186 * ap, sp.start + pad, sp.end - pad, n)
    }

    // ── Animation timer (runs ONLY while aperture/wheel/reticle/spectrum is actively animating) ──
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
            root.wheelState = PMot.stepWheel(root.wheelState, dt)
            root.reticleState = PMot.stepReticle(root.reticleState, dt)
            hubCanvas.requestPaint()
            if (!ap.active && !root.wheelState.active && !root.reticleState.active && !root.needsSpectrum) {
                animTimer.stop()
            }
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

    component Label: Text {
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
        implicitWidth: 660
        implicitHeight: 540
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

        // Unmodified scroll wheel spins the active quadrant with OutQuint inertia (never collides with Super+Scroll)
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (e) => {
                const n = root.currentItems.length
                if (n <= 0) return
                const dir = e.angleDelta.y > 0 ? -1 : 1
                root.selectedIndex = (root.selectedIndex + dir + n) % n
                root.wheelState = PMot.kickWheel(root.wheelState, dir * 0.45)
                const nd = root.spokeNodes[root.selectedIndex]
                if (nd) root.reticleState = PMot.snapReticle(root.reticleState, nd.angle)
                animTimer.start()
            }
        }

        // Keyboard controller (1–4 switch quadrant, ↑/↓/Tab select, Enter runs, printable chars start fuzzy search)
        Item {
            id: keyCatcher
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: {
                if (root.query.length > 0) { root.query = ""; root.selectedIndex = 0; hubCanvas.requestPaint() }
                else Ui.radialOpen = false
            }
            Keys.onReturnPressed: root.executeItem(root.currentItems[root.selectedIndex], false)
            Keys.onEnterPressed: root.executeItem(root.currentItems[root.selectedIndex], false)
            Keys.onUpPressed: {
                const n = root.currentItems.length; if (n > 0) root.selectedIndex = (root.selectedIndex - 1 + n) % n
                hubCanvas.requestPaint()
            }
            Keys.onDownPressed: {
                const n = root.currentItems.length; if (n > 0) root.selectedIndex = (root.selectedIndex + 1) % n
                hubCanvas.requestPaint()
            }
            Keys.onTabPressed: root.setQuadrant(root.activeQuadrant + 1)
            Keys.onPressed: (e) => {
                if (e.key === Qt.Key_Backspace) {
                    if (root.query.length > 0) { root.query = root.query.slice(0, -1); root.selectedIndex = 0; hubCanvas.requestPaint(); e.accepted = true }
                    return
                }
                if (!root.searchActive && e.text >= "1" && e.text <= "4") {
                    root.setQuadrant(parseInt(e.text) - 1)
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

        // Polar Canvas chassis
        Canvas {
            id: hubCanvas
            anchors.fill: parent
            onPaint: {
                const rps = GitHubService.repos || []
                const spark = (rps.length > 0 && rps[0].commits14d) ? rps[0].commits14d : []
                const p = root.player
                const mProg = (p && p.length > 0) ? (p.position / p.length) : -1
                PP.paintRadialChassis(getContext("2d"), width, height, {
                    aperture: root.apertureEased,
                    panelOpacity: ShellState.barValue("top", "opacity") || 0.92,
                    activeQuadrant: root.activeQuadrant,
                    wheelAngle: root.wheelState.angle,
                    reticleAngle: root.reticleState.angle,
                    spokes: root.spokeNodes,
                    selectedIndex: root.selectedIndex,
                    searchActive: root.searchActive,
                    sparkValues: spark,
                    musicProgress: mProg,
                    showSpectrum: root.needsSpectrum,
                    spectrum: AudioService.spectrum || []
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

        // 4 Quadrant Inner Ring Tabs (click to activate; click ⇄ to hot-swap module)
        Repeater {
            model: 4
            Item {
                id: qTab
                required property int index
                readonly property string slotKey: root.slotKeys[index]
                readonly property string slotMode: ((root.rcfg && root.rcfg.slots) || {})[slotKey] || "projects-github"
                readonly property bool isAct: root.activeQuadrant === index && !root.searchActive
                readonly property var pt: PM.polarToXY(330, 270, 108 * root.apertureEased, PM.quadrantSpan(index).mid)
                visible: root.apertureEased > 0.35
                x: Math.round(pt.x - width / 2)
                y: Math.round(pt.y - height / 2)
                width: qRow.implicitWidth + 12
                height: 18

                Rectangle {
                    anchors.fill: parent
                    color: qTab.isAct ? Theme.signal : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.9)
                    border.width: 1
                    border.color: qTab.isAct ? Theme.signal : Theme.hairline
                }
                Row {
                    id: qRow
                    anchors.centerIn: parent
                    spacing: 4
                    Label {
                        text: (qTab.index + 1) + " " + (root.modeLabels[qTab.slotMode] || qTab.slotMode).split(" ")[0]
                        color: qTab.isAct ? Theme.base : Theme.textSecondary
                    }
                    Label {
                        text: "⇄"
                        color: qTab.isAct ? Theme.base : Theme.signal
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor
                            onClicked: root.cycleQuadrantMode(qTab.index)
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor
                    onClicked: root.setQuadrant(qTab.index)
                }
            }
        }

        // Outer Spoke Lollipop Action Nodes (projects / music / wallpapers / folders / quick-settings / search results)
        Repeater {
            model: root.currentItems.length
            Item {
                id: node
                required property int index
                readonly property var item: root.currentItems[index] || ({ label: "", sub: "" })
                readonly property var sp: root.spokeNodes[index] || ({ x: 330, y: 270, angle: 0 })
                readonly property bool sel: index === root.selectedIndex
                visible: root.apertureEased > 0.4
                width: Math.max(92, Math.min(138, nCol.implicitWidth + 14))
                height: 30
                x: Math.round(sp.x - width / 2)
                y: Math.round(sp.y - height / 2)

                Rectangle {
                    anchors.fill: parent
                    color: node.sel ? Theme.surface : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92)
                    border.width: node.sel ? 1.5 : 1
                    border.color: node.item.alert ? Theme.warning
                                : node.sel ? Theme.signal
                                : node.item.nominal ? Theme.nominal
                                : Theme.hairline
                }
                Column {
                    id: nCol
                    anchors.centerIn: parent
                    spacing: 1
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: node.item.label || ""
                        color: node.item.alert ? Theme.warning : (node.sel ? Theme.signal : Theme.text)
                        elide: Text.ElideRight
                        width: Math.min(124, implicitWidth)
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: node.item.sub || ""
                        color: node.item.nominal ? Theme.nominal : Theme.muted
                        font.weight: Font.Medium
                    }
                }
                MouseArea {
                    anchors.fill: parent; hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: {
                        root.selectedIndex = node.index
                        root.reticleState = PMot.snapReticle(root.reticleState, node.sp.angle)
                        animTimer.start()
                    }
                    onClicked: (e) => root.executeItem(node.item, e.button === Qt.RightButton)
                }
            }
        }

        // Center Polar Core Readout / Live Fuzzy Search Ring
        Item {
            visible: root.apertureEased > 0.3
            anchors.centerIn: parent
            width: 118; height: 118

            Column {
                anchors.centerIn: parent
                width: parent.width - 12
                spacing: 3
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.searchActive ? "SEARCH // POLAR" : (root.modeLabels[root.activeMode] || "RADIAL")
                    color: Theme.signal
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.searchActive ? (root.query.toUpperCase() + "_") : ("Q" + (root.activeQuadrant + 1) + "  ·  " + root.currentItems.length + " ITEMS")
                    color: Theme.text
                    font.pixelSize: Theme.sizeSm
                    elide: Text.ElideLeft
                    width: Math.min(parent.width, implicitWidth)
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.searchActive ? "⏎ RUN  ·  ESC" : "1–4 · TYPE · SCROLL"
                    color: Theme.muted
                    font.weight: Font.Medium
                }
            }
        }
    }
}
