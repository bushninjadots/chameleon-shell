pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "./widgets/WidgetLayoutMath.js" as WM
import "./widgets/WidgetVisuals.js" as WV
import "./shadow/ShadowLook.js" as SL

// WidgetLayoutService — manages per-monitor desktop widget placement, edit mode, and HudState persistence.
Singleton {
    id: root
    property bool editMode: false
    property string selectedId: ""
    property string selectedOutput: ""    // layouts give the same ids on every display, so an id alone is not enough
    function select(output, id) { selectedOutput = output; selectedId = id }
    function isSelected(output, id) { return selectedId !== "" && selectedId === id && selectedOutput === output }
    property bool moving: false           // a widget is being dragged or resized: the editor's dock steps back
    onEditModeChanged: { if (editMode) Ui.editMode = false; else selectedId = "" }   // one editor at a time: both docks sit bottom centre
    readonly property var catalog: WM.CATALOG
    readonly property var presets: WM.PRESETS
    readonly property var allByOutput: (ShellState.hud && ShellState.hud.desktopWidgets) || ({})
    readonly property bool codingProfileActive: ContextProfile.current === "coding" && (ShellState.hud ? ShellState.hud.codingWidgetsAuto !== false : true)
    readonly property var codingByOutput: (ShellState.hud && ShellState.hud.codingWidgets) || ({})
    readonly property bool hasAny: Quickshell.screens.length > 0 && (codingProfileActive || Quickshell.screens.some(m => Array.isArray(allByOutput[m.name]) && allByOutput[m.name].length > 0))

    function _defaultBounds(m) {
        return { x: 24, y: 56, w: Math.max(1, ((m && m.width) || 1920) - 48), h: Math.max(1, ((m && m.height) || 1080) - 80) }
    }

    function _boundsForName(output) {
        const monitor = Quickshell.screens.find(m => m.name === output)
        return monitor ? _defaultBounds(monitor) : focusedBounds
    }

    function boundsFor(output) { return _boundsForName(output) }

    function widgetsFor(output) {
        const out = String(output || "")
        if (codingProfileActive) {
            const saved = codingByOutput[out]
            return Array.isArray(saved) ? fitVisible(saved, out) : WM.applyPreset("coding", _boundsForName(out))
        }
        const list = allByOutput[out]
        return Array.isArray(list) ? fitVisible(list, out) : []
    }

    // where a widget lives: on the desktop, or hanging from the screen frame (place "frame"; modules/widgets/frame/FramePanels.qml).
    // Without a screen frame there is nothing to hang from, and all of them are on the desktop.
    readonly property bool frameThere: ShellState.bezelWidth > 0
    function hangs(w) { return frameThere && Boolean(w) && w.place === "frame" }
    function deskWidgets(output) { return widgetsFor(output).filter(w => !hangs(w)) }
    function frameWidgets(output) { return widgetsFor(output).filter(w => hangs(w)) }
    readonly property bool makeRoom: ShellState.hud?.frameWidgets?.makeRoom !== false
    function setAllPlace(output, place) {
        if (["desktop", "frame"].indexOf(place) < 0) return false
        const list = savedWidgets(output)
        if (list.length) _write(output, list.map(it => it ? Object.assign({}, it, { place: place }) : it))
        return list.length > 0
    }
    // a new widget goes where all the others are, and has no box if none of them has one
    function _joined(made, list) { return list.length && list.every(w => w && w.place === "frame") ? made.map(w => Object.assign({ place: "frame" }, w)) : list.length && list.every(w => w && w.fill === "frameless") ? made.map(w => Object.assign({}, w, { fill: "frameless", fillWas: w.fill || "tinted" })) : made }

    // Edits must not persist display-specific clamping after a resolution change.
    function savedWidgets(output) {
        const saved = (codingProfileActive ? codingByOutput : allByOutput)[output]
        return Array.isArray(saved) ? saved : widgetsFor(output)
    }

    // Refit on reconnect/rescale without overwriting the saved arrangement.
    function fitVisible(list, output) {
        const m = Quickshell.screens.find(s => s.name === output)
        if (!m) return []
        const b = _defaultBounds(m)
        return list.filter(w => w && Object.prototype.hasOwnProperty.call(WM.CATALOG, w.type)).map(w => Object.assign({}, w, WM.clampRect(w, b, WM.specFor(w.type))))
    }
    function _write(output, nextList) {
        const out = String(output || "")
        if (!out || !Quickshell.screens.some(m => m.name === out)) return
        const nextMap = ShellState.clone(codingProfileActive ? codingByOutput : allByOutput)
        nextMap[out] = nextList
        ShellState.set("hud", codingProfileActive ? "codingWidgets" : "desktopWidgets", nextMap)
    }

    // Placed among the widgets as shown on this display, but saved next to the arrangement as it was saved.
    function _append(output, shown, next) {
        if (next.length <= shown.length) return
        const made = _joined([next[next.length - 1]], shown)[0]
        _write(output, savedWidgets(output).concat([made]))
        select(output, made.id)
    }
    function add(output, type, bounds) {
        const shown = widgetsFor(output)
        _append(output, shown, WM.addWidget(shown, type, bounds))
    }

    function update(output, id, patch, bounds) {
        _write(output, WM.updateWidget(savedWidgets(output), id, patch, bounds))
    }

    function remove(output, id) {
        if (isSelected(output, id)) selectedId = ""
        _write(output, WM.removeWidget(savedWidgets(output), id))
    }

    function duplicate(output, id, bounds) {
        const shown = widgetsFor(output)
        _append(output, shown, WM.duplicateWidget(shown, id, bounds))
    }
    function raise(output, id) { _write(output, WM.raiseWidget(savedWidgets(output), id)) }

    function clear(output) {
        selectedId = ""
        _write(output, [])
    }

    function applyPreset(output, presetId, bounds) {
        const plain = WM.applyPreset(presetId, bounds)
        if (!plain) return false
        const next = _joined(plain, savedWidgets(output))
        select(output, next.length ? next[0].id : "")
        _write(output, next)
        return true
    }

    readonly property string focusedOutput: {
        const name = Hyprland.focusedMonitor?.name
        const m = Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0]
        return m ? m.name : ""
    }
    readonly property var focusedBounds: _defaultBounds(Quickshell.screens.find(s => s.name === focusedOutput))
    readonly property var focusedClock: widgetsFor(focusedOutput).find(it => it && it.type === "clock") || null
    readonly property var focusedVis: widgetsFor(focusedOutput).find(it => it && it.type === "visualizer") || null

    function setWidgetStyle(output, type, style, bounds) {
        const styles = WM.stylesFor(type)
        if (!output || !styles.length) return false
        const st = styles.includes(style) ? style : WM.defaultStyle(type)
        const area = bounds || _boundsForName(output)
        const list = savedWidgets(output)
        const next = list.some(it => it && it.type === type)
            ? list.map(it => it && it.type === type
                ? Object.assign({}, it, WM.restyled(it, st)) : it)
            : WM.addWidget(list, type, area, "", { style: st })
        _write(output, next)
        if (!selectedId) select(output, next.find(it => it && it.type === type).id)
        return true
    }

    function setClockStyle(output, style, bounds) { return setWidgetStyle(output, "clock", style, bounds) }
    function setVisStyle(output, style, bounds) { return setWidgetStyle(output, "visualizer", style, bounds) }
    function setFocusedClockStyle(style) { return setClockStyle(focusedOutput, style, focusedBounds) }
    function setFocusedLyricsStyle(style) { return setWidgetStyle(focusedOutput, "lyrics", style, focusedBounds) }
    function setFocusedGamesStyle(style) { return setWidgetStyle(focusedOutput, "games", style, focusedBounds) }
    function setFocusedWeekStyle(style) { return setWidgetStyle(focusedOutput, "week", style, focusedBounds) }
    function setFocusedSongsStyle(style) { return setWidgetStyle(focusedOutput, "songs", style, focusedBounds) }
    function setFocusedHerdrStyle(style) { return setWidgetStyle(focusedOutput, "herdr", style, focusedBounds) }
    function setFocusedWikiStyle(style) { return setWidgetStyle(focusedOutput, "wiki", style, focusedBounds) }
    function setFocusedVisStyle(style) { return setVisStyle(focusedOutput, style, focusedBounds) }
    function setVisFullWidth(output, on, bounds) {
        if (!output) return false
        const area = bounds || _boundsForName(output)
        const list = savedWidgets(output)
        if (!list.some(it => it && it.type === "visualizer")) return false
        const spec = WM.specFor("visualizer")
        _write(output, list.map(it => {
            if (!it || it.type !== "visualizer") return it
            const defSz = WM.suggestedSizeFor("visualizer", it.style || "horizon")
            const rect = on
                ? { x: area.x, y: it.y, w: area.w, h: it.h }
                : { x: WM.snap(area.x + Math.round((area.w - defSz.w) / 2), WM.GRID), y: it.y, w: defSz.w, h: it.h }
            return Object.assign({}, it, WM.clampRect(rect, area, spec))
        }))
        return true
    }
    function setFocusedVisFullWidth(on) { return setVisFullWidth(focusedOutput, on, focusedBounds) }
    // the visualiser widgets' shape on the focused display: visCount / visCaps / visWeight / visLean / visBend
    // and the helix's own (components/vis/visShape.mjs and VisShapeFields.js read and clamp them); undefined clears one back to the style's own
    function setFocusedVisShape(key, value) {
        if (["visCount", "visCaps", "visWeight", "visLean", "visBend", "helixAngle", "helixInks", "helixReact", "helixTurn"].indexOf(key) < 0) return false
        const list = savedWidgets(focusedOutput)
        if (!list.some(it => it && it.type === "visualizer")) return false
        _write(focusedOutput, list.map(it => {
            if (!it || it.type !== "visualizer") return it
            const next = Object.assign({}, it)
            if (value === undefined || value === null) delete next[key]; else next[key] = value
            return next
        }))
        return true
    }
    function applyFocusedPreset(presetId) { return applyPreset(focusedOutput, presetId, focusedBounds) }
    function setFocusedFill(fill) { setAllFill(focusedOutput, fill, focusedBounds) }
    function setFocusedTone(tone) { setAllTone(focusedOutput, tone, focusedBounds) }
    function clearFocused() { clear(focusedOutput) }

    function setAllFill(output, fill, bounds) {
        const fl = WM.FILLS.indexOf(fill) >= 0 ? fill : "tinted"
        const list = savedWidgets(output)
        if (!list.length) { _write(output, WM.addWidget([], "clock", bounds, "", { style: "editorial", fill: fl, tone: "prism" })); return }
        _write(output, list.map(it => it ? Object.assign({}, it, { fill: fl }) : it))
    }

    function setAllTone(output, tone, bounds) {
        const tn = WM.TONES.indexOf(tone) >= 0 ? tone : "prism"
        const list = savedWidgets(output)
        if (!list.length) { _write(output, WM.addWidget([], "clock", bounds, "", { style: "editorial", fill: "tinted", tone: tn })); return }
        _write(output, list.map(it => it ? Object.assign({}, it, { tone: tn }) : it))
    }

    // every widget on every display, in both arrangements (the usual one and the coding one)
    readonly property var allLists: Object.values(codingProfileActive ? codingByOutput : allByOutput).filter(l => Array.isArray(l))
    function dressAll(change) {
        for (const key of ["desktopWidgets", "codingWidgets"]) {
            const map = ShellState.clone((ShellState.hud || {})[key] || {})
            for (const out of Object.keys(map)) if (Array.isArray(map[out])) map[out] = change(map[out])
            if (Object.keys(map).length) ShellState.set("hud", key, map)
        }
    }

    // the shadow of one widget, given to every widget here
    function setAllShadow(output, from) {
        const own = SL.ofWidget(from)
        const list = savedWidgets(output)
        if (list.length) _write(output, list.map(it => it ? Object.assign({}, it, own) : it))
        return list.length > 0
    }

    // Visual axis (WidgetVisuals.js): one validated field on one widget, or the visual of every widget on one output
    function setVisualField(output, id, field, value, bounds) {
        const p = WV.patch(field, value)
        if (!p || !widgetsFor(output).some(it => it && it.id === id)) return false
        update(output, id, p, bounds || _boundsForName(output))
        return true
    }
    function applyVisualToOutput(output, field, value) {
        const next = WV.applyToAll(savedWidgets(output), field, value)
        if (!next) return false
        if (next.length) _write(output, next)
        return true
    }

    IpcHandler {
        target: "widgets"
        function visual(v: string): string {
            if (!root.focusedOutput) return "ERR: no monitor"
            return root.applyVisualToOutput(root.focusedOutput, "visual", v) ? "OK" : "ERR: unknown visual '" + v + "'"
        }
        function widgetVisual(id: string, field: string, value: string): string {
            if (!root.focusedOutput) return "ERR: no monitor"
            return root.setVisualField(root.focusedOutput, id, field, value) ? "OK" : "ERR: unknown widget, field or value"
        }
        function codingAuto(on: bool): void { ShellState.set("hud", "codingWidgetsAuto", on) }
        function style(type: string, st: string): string {
            if (!root.focusedOutput) return "ERR: no monitor"
            if (!WM.stylesFor(type).includes(st)) return "ERR: unknown widget style"
            root.setWidgetStyle(root.focusedOutput, type, st, root.focusedBounds)
            return "OK"
        }
        function edit(): void { root.editMode = !root.editMode }
        function place(where: string): string {
            if (!root.focusedOutput) return "ERR: no monitor"
            if (where === "frame" && !root.frameThere) return "ERR: turn on the screen frame first"
            return root.setAllPlace(root.focusedOutput, where) ? "OK" : "ERR: no widgets here, or not desktop / frame"
        }
        function add(type: string): string {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (!m) return "ERR: no monitor"
            root.add(m.name, type || "clock", root._defaultBounds(m))
            return "OK"
        }
        function clockStyle(style: string): string {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (!m) return "ERR: no monitor"
            root.setClockStyle(m.name, style, root._defaultBounds(m))
            return "OK"
        }
        function visStyle(style: string): string {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (!m) return "ERR: no monitor"
            root.setVisStyle(m.name, style, root._defaultBounds(m))
            return "OK"
        }
        function fill(f: string): void {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (m) root.setAllFill(m.name, f, root._defaultBounds(m))
        }
        function shadow(look: string): string {
            return SL.LOOKS.includes(look) && root.setAllShadow(root.focusedOutput, { shadow: look }) ? "OK" : "ERR: no widgets here, or not auto / soft / halo / hard / off"
        }
        function desk(name: string): string {
            return Shadows.setStyle(name) ? "OK" : "ERR: not shadows / boxes / borders"
        }
        function border(part: string, on: bool): string {
            return Shadows.setLines(part === "all" ? "" : part, on) ? "OK" : "ERR: not all / bar / frame / windows / widgets / panels"
        }
        function tone(t: string): void {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (m) root.setAllTone(m.name, t, root._defaultBounds(m))
        }
        function preset(name: string): string {
            const m = Hyprland.focusedMonitor || Quickshell.screens[0]
            if (!m) return "ERR: no monitor"
            return root.applyPreset(m.name, name, root._defaultBounds(m)) ? "OK" : "ERR: unknown preset '" + name + "'"
        }
        function clear(output: string): void {
            const name = output || (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "")
            if (name) root.clear(name)
        }
    }
}
