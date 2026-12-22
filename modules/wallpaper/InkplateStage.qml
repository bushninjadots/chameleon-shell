pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components
import "./InkplateEngine.js" as IE
import "./WallpaperList.js" as WL
import "./ProceduralCatalog.js" as SilkCatalog
import "./views"
import "./views/WallViewSchema.js" as WVS

// InkplateStage — compact Inkplate Darkroom + 7 spatial skwd-style wallpaper views over Matugen SilkField & PointerInkLayer.
Item {
    id: root

    property bool showStars: false; property string searchQuery: ""; property bool expandedPreview: false; property bool livePreview: false; property bool active: true
    readonly property bool backdropOn: String((ShellState.layout || {}).wallBackdrop || "backdrop") !== "transparent"
    property var filteredList: []; property int curIdx: 0; property string selectedPath: WallpaperService.current || ""; property int browseDir: 0
    property real applyPulse: 0; property var stars: []; property var outputs: ({})
    property string outputTarget: "All outputs"; property string fitMode: "Fill"; property string speedMode: "Normal"; property string statusMsg: ""
    property string viewMode: (ShellState.layout || {}).wallView || "darkroom"; property var viewCfg: WVS.mergeConfig(null); property bool settingsOpen: false
    property string _origWallpaper: WallpaperService.current || ""; property bool _previewDirty: false; property var _previewOutputs: []; property bool _openedOnce: false; property bool _rebuilding: false; property bool _pendingColorReselect: false; property var pendingApply: null
    property real _time: 0; property real _idleAcc: 0; property real _clock: 0; property real _lastInput: -9; property real _mx: -999; property real _my: -999; property real _mouseStrength: 0; property real openT: 0

    signal dismissRequested()

    readonly property bool isSpatial: viewMode !== "darkroom"
    readonly property bool whActive: WallhavenService.active
    readonly property var sourceList: whActive ? WallhavenService.items : WallpaperService.files
    readonly property var curItem: (curIdx >= 0 && curIdx < filteredList.length) ? filteredList[curIdx] : null
    readonly property string curPreviewUrl: !curItem ? "" : (curItem.isRemote ? String(curItem.thumb || curItem.entry.thumb || curItem.entry.path || "") : IE.toFileUrl(curItem.path))
    readonly property string curSampleUrl: !curItem ? "" : (curItem.thumb || curPreviewUrl)
    readonly property var activePalette: (!root.whActive && WallpaperService.swatchFor === root.selectedPath && WallpaperService.swatch.length) ? WallpaperService.swatch : (proofCanvasItem ? proofCanvasItem.sampledPalette : [])
    readonly property string accentCss: activePalette.length >= 4 ? String(activePalette[3]) : (activePalette.length ? String(activePalette[activePalette.length - 1]) : "")
    readonly property var proofCanvasItem: darkroomLoader.item ? darkroomLoader.item.proofCanvas : null

    function _initOpen() {
        if (!root.active) { _openedOnce = false; openT = 0; root.settingsOpen = false; root._revertPreview(); swatchTimer.stop(); searchDebounce.stop(); return }
        openT = 1; if (_openedOnce) return; _openedOnce = true
        root._origWallpaper = WallpaperService.current || ""; root._previewDirty = false; root._previewOutputs = []
        if (WallpaperService.current) root.selectedPath = WallpaperService.current; if (!whActive) WallpaperService.scan(true)
        rebuildList(); Qt.callLater(() => root.forceActiveFocus())
    }
    onActiveChanged: _initOpen()
    Component.onDestruction: { if (prefsSave.running) { prefsSave.stop(); root._writePrefs() } root._revertPreview() }
    onSearchQueryChanged: { if (activeHeader && activeHeader.searchField.text !== root.searchQuery) activeHeader.searchField.text = root.searchQuery; searchDebounce.restart() }
    Timer { id: searchDebounce; interval: 60; onTriggered: root.rebuildList() }
    onShowStarsChanged: rebuildList()
    Component.onCompleted: _initOpen()
    Behavior on openT { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    readonly property string layoutWallView: (ShellState.layout || {}).wallView || "darkroom"
    onLayoutWallViewChanged: if (viewMode !== layoutWallView && WVS.MODES.indexOf(layoutWallView) >= 0) viewMode = layoutWallView
    onViewModeChanged: {
        if (viewMode === "darkroom") settingsOpen = false
        if ((ShellState.layout || {}).wallView !== viewMode) ShellState.set("layout", "wallView", viewMode)
    }

    function setViewMode(m) {
        if (WVS.MODES.indexOf(m) >= 0) { viewMode = m; root.forceActiveFocus() }
    }
    function cycleView(dir) {
        const i = WVS.MODES.indexOf(viewMode)
        setViewMode(WVS.MODES[WVS.wrapIndex((i < 0 ? 0 : i) + (dir || 1), WVS.MODES.length)])
    }
    function updateViewSetting(m, k, v) { const next = WVS.mergeConfig(root.viewCfg); next[m][k] = v; root.viewCfg = next; savePrefs() }
    function resetViewSetting(m) { const next = WVS.mergeConfig(root.viewCfg); next[m] = WVS.defaultFor(m); root.viewCfg = next; savePrefs() }
    function applyPremade(p) { if (!p) return; const next = WVS.mergeConfig(root.viewCfg); Object.assign(next[p.mode], p.values || {}); root.viewCfg = next; savePrefs(); setViewMode(p.mode) }

    property var _entryCache: ({})
    function rebuildList() {
        const active = WallhavenService.active
        const list = (active ? WallhavenService.items : WallpaperService.files) || []
        const q = searchQuery.trim().toLowerCase()
        const out = active ? WL.remoteEntries(list, q)
            : WL.localEntries(list, root._entryCache, WallpaperService.thumbFor, q, root.showStars && root.stars.length > 0, root.stars)
        const prevPath = root.selectedPath
        _rebuilding = true; filteredList = out; _rebuilding = false
        root.selectedPath = prevPath
        if (!out.length) { curIdx = -1; if (darkroomLoader.item) darkroomLoader.item.strip.setCurrentIndex(-1); return }
        const found = root.selectedPath ? out.findIndex(x => x.path === root.selectedPath) : -1
        const nextIdx = found >= 0 ? found : 0
        curIdx = nextIdx
        if (darkroomLoader.item) darkroomLoader.item.syncStrip(nextIdx)
        if (root.selectedPath !== out[nextIdx].path) root.selectedPath = out[nextIdx].path
        if (!out[nextIdx].isRemote) WallpaperService.requestSwatch(out[nextIdx].path)
        if (root.livePreview && prevPath && out[nextIdx].path !== prevPath) previewTimer.restart()
    }

    function _syncSelection(i, dir) {
        root._pendingColorReselect = false
        if (i !== root.curIdx && dir && silk.visible) silk.kick(dir)
        root.browseDir = dir || 0; root.curIdx = i; root.selectedPath = filteredList[i].path
        if (!filteredList[i].isRemote) swatchTimer.restart()
        if (whActive && i >= filteredList.length - 4 && WallhavenService.hasMore && !WallhavenService.loading) WallhavenService.loadMore()
        if (root.livePreview) previewTimer.restart()
    }
    function chooseColor(index) { root.selectedPath = ""; WallpaperService.colorChoice = index; if (WallpaperService.indexing) root._pendingColorReselect = true; else root.rebuildList() }
    function selectIndex(idx, dir) {
        if (!filteredList.length) return
        const i = ((idx % filteredList.length) + filteredList.length) % filteredList.length
        if (darkroomLoader.item) darkroomLoader.item.strip.finishWheel()
        _syncSelection(i, dir)
        if (darkroomLoader.item) darkroomLoader.item.strip.setCurrentIndex(i)
    }
    function setLocalSort(mode) { WallhavenService.active = false; if (WallpaperService.sortMode !== mode) { root.selectedPath = ""; WallpaperService.setSort(mode) } else if (root.filteredList.length > 0) root.selectIndex(0, -1) }
    function refreshLocal() { WallhavenService.active = false; WallpaperService.refresh() }
    function savePrefs() { prefsSave.restart() }
    function toggleStar() { if (!curItem || curItem.isRemote) return; const p = curItem.path; root.stars = root.stars.indexOf(p) >= 0 ? root.stars.filter(x => x !== p) : root.stars.concat([p]); if (root.showStars) rebuildList(); savePrefs() }
    function selectRandom() { if (root.filteredList.length > 1) root.selectIndex(root.curIdx + 1 + Math.floor(Math.random() * (root.filteredList.length - 1)), 1) }
    function _runLivePreview() { if (!root.livePreview || !root.active || !curItem || curItem.isRemote || !curItem.path) return; if (root._previewOutputs.indexOf(root.outputTarget) < 0) root._previewOutputs = root._previewOutputs.concat([root.outputTarget]); WallpaperService.preview(curItem.path, { output: root.outputTarget, fit: root.fitMode, dir: root.browseDir, useInk: true }); root._previewDirty = (curItem.path !== root._origWallpaper) }
    function _revertPreview() {
        previewTimer.stop(); const outs = root._previewOutputs
        if (root._previewDirty && root._origWallpaper && outs.length) {
            const target = outs.length === 1 ? outs[0] : "All outputs"
            const fit = root.outputs[target] ? root.outputs[target].fit : root.fitMode
            WallpaperService.preview(root._origWallpaper, { output: target, fit: fit, dir: -root.browseDir, useInk: true })
        }
        root._previewDirty = false; root._previewOutputs = []
    }
    function toggleLivePreview() { root.livePreview = !root.livePreview; savePrefs(); if (root.livePreview) root._runLivePreview(); else root._revertPreview() }
    function _finishApplied(path, title) {
        previewTimer.stop(); root._previewDirty = false; root._previewOutputs = []; root._origWallpaper = path
        const nextOut = Object.assign({}, root.outputs); nextOut[root.outputTarget] = { path: path, name: title, fit: root.fitMode }
        root.outputs = nextOut; root.statusMsg = qsTr("Set on %1 · %2").arg(root.outputTarget).arg(title)
        savePrefs(); bracketAnim.restart()
        if (darkroomLoader.item) darkroomLoader.item.rippleDelay.restart()
    }
    function applyCurrent() {
        if (!curItem) return
        const item = curItem, requestId = "inkplate-" + Date.now() + "-" + Math.random().toString(36).slice(2)
        const opts = { output: root.outputTarget, fit: root.fitMode, dir: root.browseDir }
        if (item.isRemote) { if (!item.entry.localPath) root.statusMsg = qsTr("Downloading %1…").arg(item.title); WallhavenService.applyItem(item.entry, opts); return }
        root.pendingApply = { requestId: requestId, title: item.title }; root.statusMsg = qsTr("Applying %1…").arg(item.title)
        WallpaperService.apply(item.path, Object.assign({}, opts, { requestId: requestId }))
    }

    Connections {
        target: WallpaperService
        function onStudioApplyFinished(path, scheme, output, requestId, wallpaperOk, matugenResult) { const pending = root.pendingApply; if (!pending || pending.requestId !== requestId) return; root.pendingApply = null; if (wallpaperOk) root._finishApplied(path, pending.title); else root.statusMsg = matugenResult === "superseded" ? qsTr("Wallpaper apply was replaced before it finished.") : qsTr("Could not apply %1.").arg(pending.title) }
        function onFilesChanged() { if (!root.whActive) Qt.callLater(() => { if (!root.whActive) root.rebuildList() }) }
        function onIndexingChanged() { if (!WallpaperService.indexing && root._pendingColorReselect && !root.whActive) { root._pendingColorReselect = false; root.selectedPath = ""; root.rebuildList() } }
    }
    Connections {
        target: WallhavenService
        // defer one tick: the sourceList / whActive bindings update after the change signal, so a synchronous rebuild read the old list
        function onActiveChanged() { Qt.callLater(() => root.rebuildList()) }
        function onItemsChanged() { if (WallhavenService.active) Qt.callLater(() => { if (WallhavenService.active) root.rebuildList() }) }
        function onItemApplied(path, title) { root._finishApplied(path, title) }
    }
    Timer { id: previewTimer; interval: 140; onTriggered: root._runLivePreview() }
    Timer { id: swatchTimer; interval: 70; onTriggered: if (root.curItem && !root.curItem.isRemote) WallpaperService.requestSwatch(root.curItem.path) }
    function _writePrefs() { prefsFile.setText(JSON.stringify({ stars: root.stars, outputs: root.outputs, output: root.outputTarget, fit: root.fitMode, speed: root.speedMode, livePreview: root.livePreview, viewCfg: root.viewCfg }, null, 2) + "\n") }
    Timer { id: prefsSave; interval: 220; onTriggered: root._writePrefs() }
    FileView {
        id: prefsFile; path: Quickshell.env("HOME") + "/.local/state/chameleon/inkplate.json"; atomicWrites: true; printErrors: false
        onLoaded: { try { const j = JSON.parse(prefsFile.text()); if (Array.isArray(j.stars)) root.stars = j.stars; if (j.outputs && typeof j.outputs === "object") root.outputs = j.outputs; if (j.output) root.outputTarget = String(j.output); if (j.fit === "Fill" || j.fit === "Fit") root.fitMode = j.fit; if (IE.SPEED_MS[j.speed]) root.speedMode = j.speed; if (typeof j.livePreview === "boolean") root.livePreview = j.livePreview; if (j.viewCfg) root.viewCfg = WVS.mergeConfig(j.viewCfg) } catch (e) {} }
    }
    Process {
        id: importProc; command: [Quickshell.shellDir + "/tools/wall-import.sh"]
        stdout: StdioCollector { onStreamFinished: { const lines = text.trim().split("\n").filter(s => s.length > 0); if (lines.length) { root.showStars = false; root.searchQuery = ""; WallhavenService.active = false; root.selectedPath = lines[0]; WallpaperService.refresh(); root.statusMsg = qsTr("%1 imported").arg(lines.length) } } }
    }
    FrameAnimation {
        running: root.active && !Theme.reducedMotion
        onTriggered: {
            const dt = Math.min(0.05, frameTime); root._clock += dt; root._idleAcc += dt
            if (stageHover.hovered) {
                const px = stageHover.point.position.x, py = stageHover.point.position.y
                if (Math.abs(px - root._mx) + Math.abs(py - root._my) > 0.5) root._lastInput = root._clock
                root._mx = px; root._my = py; root._mouseStrength = Math.min(1, root._mouseStrength + 0.14)
            } else if (root._mouseStrength > 0) { root._mouseStrength = Math.max(0, root._mouseStrength - 0.08); root._lastInput = root._clock }
            const mv = darkroomLoader.item ? darkroomLoader.item.strip.moving : (spatialLoader.item ? spatialLoader.item.viewHost.moving : false)
            if (silk.settling || mv || root._clock - root._lastInput < 1.5 || root._idleAcc >= 1 / 15) { root._time += root._idleAcc; root._idleAcc = 0 }
        }
    }
    SequentialAnimation { id: bracketAnim; NumberAnimation { target: root; property: "applyPulse"; to: 1.0; duration: Theme.animMs(140); easing.type: Easing.OutCubic } NumberAnimation { target: root; property: "applyPulse"; to: 0.0; duration: Theme.animMs(360); easing.type: Easing.OutCubic } }

    readonly property var activeHeader: darkroomLoader.item ? darkroomLoader.item.hdr : (spatialLoader.item ? spatialLoader.item.hdr : null)
    function _gridMode() { return root.viewMode === "hex" || root.viewMode === "wall" || root.viewMode === "collection" }
    focus: true
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape) {
            if (activeHeader && activeHeader.searchField.activeFocus) { root.forceActiveFocus(); e.accepted = true; return }
            if (root.settingsOpen) { root.settingsOpen = false; root.forceActiveFocus(); e.accepted = true; return }
            if (spatialLoader.item && spatialLoader.item.viewHost.handleBack()) { e.accepted = true; return }
            if (root.searchQuery.length > 0) { root.searchQuery = ""; root.forceActiveFocus() }
            else if (root.expandedPreview) root.expandedPreview = false
            else root.dismissRequested()
            e.accepted = true; return
        }
        if ((activeHeader && activeHeader.searchField.activeFocus) || (activeHeader && activeHeader.whBar.textFocused)) return
        const step = (e.modifiers & Qt.ShiftModifier) ? 10 : 1
        if (e.key === Qt.Key_Left || e.key === Qt.Key_H) { if (root.isSpatial && spatialLoader.item) spatialLoader.item.viewHost.step(-step, 0); else root.selectIndex(root.curIdx - step, -1); e.accepted = true }
        else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) { if (root.isSpatial && spatialLoader.item) spatialLoader.item.viewHost.step(step, 0); else root.selectIndex(root.curIdx + step, 1); e.accepted = true }
        else if (e.key === Qt.Key_Up || e.key === Qt.Key_K) { if (root._gridMode() && spatialLoader.item) spatialLoader.item.viewHost.step(0, -1); else if (root.isSpatial && spatialLoader.item) spatialLoader.item.viewHost.step(-step, 0); else root.selectIndex(root.curIdx - step, -1); e.accepted = true }
        else if (e.key === Qt.Key_Down || e.key === Qt.Key_J) { if (root._gridMode() && spatialLoader.item) spatialLoader.item.viewHost.step(0, 1); else if (root.isSpatial && spatialLoader.item) spatialLoader.item.viewHost.step(step, 0); else root.selectIndex(root.curIdx + step, 1); e.accepted = true }
        else if (e.key === Qt.Key_Home) { root.selectIndex(0, -1); e.accepted = true }
        else if (e.key === Qt.Key_End) { root.selectIndex(root.filteredList.length - 1, 1); e.accepted = true }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { if (!(root.isSpatial && spatialLoader.item && spatialLoader.item.viewHost.activateCurrent())) root.applyCurrent(); e.accepted = true }
        else if (e.key === Qt.Key_V) { root.cycleView(e.modifiers & Qt.ShiftModifier ? -1 : 1); e.accepted = true }
        else if (e.key === Qt.Key_G && root.isSpatial) { root.settingsOpen = !root.settingsOpen; e.accepted = true }
        else if (e.key === Qt.Key_R) { root.selectRandom(); e.accepted = true }
        else if (e.key === Qt.Key_F) { root.toggleStar(); e.accepted = true }
        else if (e.key === Qt.Key_E && activeHeader) { activeHeader.fxBar.cycle(e.modifiers & Qt.ShiftModifier ? -1 : 1); e.accepted = true }
        else if (e.key === Qt.Key_P) { root.toggleLivePreview(); e.accepted = true }
        else if (e.key === Qt.Key_Slash && activeHeader) { activeHeader.searchField.forceActiveFocus(); e.accepted = true }
    }

    MouseArea { anchors.fill: parent; onClicked: root.dismissRequested() }
    Rectangle { anchors.fill: parent; enabled: false; visible: root.backdropOn; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.74, Theme.hudScrimAlpha)) }
    HoverHandler { id: stageHover; enabled: root.backdropOn && silk.visible && !Theme.reducedMotion; blocking: false }
    SilkField {
        id: silk; anchors.fill: parent; visible: root.backdropOn && root.active && width > 0 && height > 0 && silk.look !== "off"; opacity: root.openT
        look: ((ShellState.layout || {}).wallProcedural === "silk") ? SilkCatalog.silk((ShellState.layout || {}).wallProceduralParams || {}).look : ((ShellState.layout || {}).inkBackdrop || "ribbons")
        time: root._time; pulse: root.applyPulse; swatch: root.activePalette; mouseStrength: root._mouseStrength; mousePos: Qt.vector2d(root._mx, root._my)
    }
    PointerInkLayer { anchors.fill: parent; z: 55; active: root.active }

    Loader { id: darkroomLoader; anchors.fill: parent; active: !root.isSpatial; sourceComponent: darkroomComp }
    Loader { id: spatialLoader; anchors.fill: parent; active: root.isSpatial; sourceComponent: spatialComp }

    Component {
        id: darkroomComp
        Item {
            readonly property alias proofCanvas: proofCanvas
            readonly property alias strip: strip
            readonly property alias hdr: hdr
            readonly property alias rippleDelay: rippleDelay
            function syncStrip(i) { strip.snapTo(i); if (strip.width <= 0) Qt.callLater(() => { if (root.curIdx >= 0) strip.snapTo(root.curIdx) }) }
            Timer { id: rippleDelay; interval: 60; onTriggered: proofCanvas.triggerApplyRipple() }
            Item {
                width: root.expandedPreview ? Math.min(1360, parent.width - 36) : Math.min(1120, Math.max(700, parent.width - 110))
                height: root.expandedPreview ? Math.min(760, parent.height - 48) : Math.min(620, Math.max(468, parent.height - 110))
                anchors.centerIn: parent; opacity: root.openT; scale: Theme.reducedMotion ? 1.0 : (0.975 + 0.025 * root.openT)
                MouseArea { anchors.fill: parent; z: -2 }
                Rectangle { anchors.fill: parent; z: -1; visible: root.backdropOn; radius: Theme.corner(10); color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.84); border.width: 1; border.color: Theme.hairline }
                ColumnLayout {
                    anchors { fill: parent; margins: 12 }
                    spacing: 8
                    WallHeaderBar { id: hdr; Layout.fillWidth: true; viewMode: root.viewMode; whActive: root.whActive; showStars: root.showStars; starCount: root.stars.length; searchQuery: root.searchQuery; livePreview: root.livePreview; settingsOpen: root.settingsOpen; expandedPreview: root.expandedPreview
                        onShowAllClicked: { WallhavenService.active = false; root.showStars = false }
                        onShowStarsClicked: { WallhavenService.active = false; root.showStars = true }
                        onToggleWallhavenClicked: { WallhavenService.active = !WallhavenService.active; if (WallhavenService.active && !WallhavenService.items.length) WallhavenService.activate() }
                        onSearchEdited: t => { if (root.searchQuery !== t) root.searchQuery = t }
                        onSearchAccepted: root.forceActiveFocus(); onSearchDown: root.forceActiveFocus(); onViewSelected: m => root.setViewMode(m); onToggleSettingsClicked: root.settingsOpen = !root.settingsOpen
                        onStudioClicked: { const p = root.curItem && !root.curItem.isRemote ? root.curItem.path : ""; root.dismissRequested(); WallpaperStudioService.openWith("", p) }
                        onCloseClicked: root.dismissRequested(); onSortSelected: m => root.setLocalSort(m); onRefreshClicked: root.refreshLocal(); onToggleLiveClicked: root.toggleLivePreview(); onRandomClicked: root.selectRandom()
                        onImportClicked: if (!importProc.running) importProc.running = true
                        onColorPicked: c => root.chooseColor(c); onReturnFocusRequested: root.forceActiveFocus()
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; opacity: 0.45; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
                    RowLayout {
                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 12; z: 1
                        Rectangle {
                            id: proofBox; Layout.fillWidth: true; Layout.fillHeight: true; clip: true; radius: Theme.corner(6); color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.34); border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
                            InkplateCanvas { id: proofCanvas; anchors.fill: parent; sourceUrl: root.curPreviewUrl; sampleUrl: root.curSampleUrl; fitMode: root.fitMode; speedMode: root.speedMode; direction: root.browseDir; active: root.active }
                            Text { visible: root.filteredList.length === 0; anchors.centerIn: parent; text: WallhavenService.loading || WallpaperService.scanning ? qsTr("LOADING WALLPAPERS…") : root.showStars ? qsTr("NO STARRED WALLPAPERS") : qsTr("NO MATCHING WALLPAPERS"); color: Theme.muted; font { family: Theme.fontMono; pixelSize: Theme.sizeMd } }
                            MouseArea { visible: root.expandedPreview; anchors { top: parent.top; right: parent.right; margins: 10 } width: 24; height: 24; Accessible.role: Accessible.Button; Accessible.name: qsTr("Close preview"); onClicked: root.expandedPreview = false; Rectangle { anchors.fill: parent; radius: Theme.corner(3); color: Theme.signal; Text { anchors.centerIn: parent; text: "✕"; color: Theme.base; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } } } }
                            WheelHandler { orientation: Qt.Vertical | Qt.Horizontal; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad; onWheel: e => strip.handleWheel(e) }
                        }
                        InkplateInspector { visible: !root.expandedPreview; Layout.preferredWidth: 238; Layout.alignment: Qt.AlignTop; currentNumber: Math.max(1, root.curIdx + 1); totalCount: root.filteredList.length; titleText: root.curItem ? root.curItem.title : ""; dimensionsText: proofCanvas.dimensionsText; paletteColors: root.activePalette; starred: !root.whActive && root.curItem !== null && root.stars.indexOf(root.curItem.path) >= 0; outputTarget: root.outputTarget; fitMode: root.fitMode; speedMode: root.speedMode; hasSelection: root.curItem !== null; expandedPreview: root.expandedPreview; statusText: root.statusMsg || (root.outputs[root.outputTarget] ? qsTr("Active · %1").arg(root.outputs[root.outputTarget].name) : ""); onStarToggled: root.toggleStar()
                            onOutputChangedTo: o => { root.outputTarget = o; root.savePrefs(); if (root.livePreview) previewTimer.restart() }
                            onFitChangedTo: f => { root.fitMode = f; root.savePrefs(); if (root.livePreview) previewTimer.restart() }
                            onSpeedChangedTo: s => { root.speedMode = s; root.savePrefs() }
                            onApplyRequested: root.applyCurrent(); onExpandToggled: root.expandedPreview = !root.expandedPreview
                        }
                    }
                    InkplateStrip { id: strip; visible: !root.expandedPreview; Layout.fillWidth: true; Layout.preferredHeight: 118; modelList: root.filteredList; curIdx: root.curIdx; stars: root.stars; applyPulse: root.applyPulse; time: root._time; previewCenterX: proofBox.width * 0.5; accentCss: root.accentCss
                        onTileSelected: (i, d) => { root.forceActiveFocus(); root.selectIndex(i, d) }
                        onTileTracked: (i, d) => { if (!root._rebuilding) root._syncSelection(i, d) }
                        onTileApplied: i => { root.forceActiveFocus(); root.selectIndex(i, 0); root.applyCurrent() }
                    }
                }
            }
        }
    }

    Component {
        id: spatialComp
        Item {
            readonly property alias hdr: spHdr
            readonly property alias viewHost: viewHost
            opacity: root.openT
            Rectangle {
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                height: spHdr.implicitHeight + 16; radius: Theme.corner(8); color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Math.max(0.84, Theme.glassFloor)); border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16); z: 10
                MouseArea { anchors.fill: parent }
                WallHeaderBar { id: spHdr; viewMode: root.viewMode; viewCfg: root.viewCfg; whActive: root.whActive; showStars: root.showStars; starCount: root.stars.length; searchQuery: root.searchQuery; livePreview: root.livePreview; settingsOpen: root.settingsOpen; expandedPreview: false
                    anchors { fill: parent; margins: 10; topMargin: 8; bottomMargin: 8 }
                    onShowAllClicked: { WallhavenService.active = false; root.showStars = false }
                    onShowStarsClicked: { WallhavenService.active = false; root.showStars = true }
                    onToggleWallhavenClicked: { WallhavenService.active = !WallhavenService.active; if (WallhavenService.active && !WallhavenService.items.length) WallhavenService.activate() }
                    onSearchEdited: t => { if (root.searchQuery !== t) root.searchQuery = t }
                    onSearchAccepted: root.forceActiveFocus(); onSearchDown: root.forceActiveFocus(); onViewSelected: m => root.setViewMode(m); onViewSettingChanged: (m, k, v) => root.updateViewSetting(m, k, v); onToggleSettingsClicked: root.settingsOpen = !root.settingsOpen
                    onStudioClicked: { const p = root.curItem && !root.curItem.isRemote ? root.curItem.path : ""; root.dismissRequested(); WallpaperStudioService.openWith("", p) }
                    onCloseClicked: root.dismissRequested(); onSortSelected: m => root.setLocalSort(m); onRefreshClicked: root.refreshLocal(); onToggleLiveClicked: root.toggleLivePreview(); onRandomClicked: root.selectRandom()
                    onImportClicked: if (!importProc.running) importProc.running = true
                    onColorPicked: c => root.chooseColor(c); onReturnFocusRequested: root.forceActiveFocus()
                }
            }
            WallViewHost { id: viewHost; viewMode: root.viewMode; modelList: root.filteredList; curIdx: root.curIdx; stars: root.stars; applyPulse: root.applyPulse; viewCfg: root.viewCfg; hslMap: WallpaperService.hsl
                anchors { top: parent.top; topMargin: spHdr.implicitHeight + 36; bottom: dock.top; bottomMargin: 10; left: parent.left; right: drawer.visible ? drawer.left : parent.right; leftMargin: 12; rightMargin: 12 }
                onSelected: (i, d) => { root.forceActiveFocus(); if (i !== root.curIdx && root.filteredList[i]) root._syncSelection(i, d) }
                onApplied: i => { root.forceActiveFocus(); if (root.filteredList[i]) { root._syncSelection(i, 0); root.applyCurrent() } }
            }
            WallViewSettings { id: drawer; z: 12; viewMode: root.viewMode; viewCfg: root.viewCfg; open: root.settingsOpen
                anchors { right: parent.right; rightMargin: 12; verticalCenter: viewHost.verticalCenter }
                onSettingChanged: (m, k, v) => root.updateViewSetting(m, k, v); onResetRequested: m => root.resetViewSetting(m); onPremadeSelected: p => root.applyPremade(p)
                onImportedSkwd: (cfg, am) => { root.viewCfg = cfg; root.savePrefs(); if (am && am !== "darkroom") root.setViewMode(am) }
                onCloseRequested: root.settingsOpen = false
            }
            WallSpatialDock { id: dock; z: 10; currentNumber: Math.max(1, root.curIdx + 1); totalCount: root.filteredList.length; titleText: root.curItem ? root.curItem.title : ""; dimensionsText: root.curItem ? (root.curItem.isRemote ? (root.curItem.entry?.resolution || "WALLHAVEN") : "LOCAL") : "—"; paletteColors: root.activePalette; starred: !root.whActive && root.curItem !== null && root.stars.indexOf(root.curItem.path) >= 0; outputTarget: root.outputTarget; fitMode: root.fitMode; hasSelection: root.curItem !== null; statusText: root.statusMsg; onStarToggled: root.toggleStar()
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 12 }
                onOutputChangedTo: o => { root.outputTarget = o; root.savePrefs(); if (root.livePreview) previewTimer.restart() }
                onFitChangedTo: f => { root.fitMode = f; root.savePrefs(); if (root.livePreview) previewTimer.restart() }
                onApplyRequested: root.applyCurrent()
            }
        }
    }
}
