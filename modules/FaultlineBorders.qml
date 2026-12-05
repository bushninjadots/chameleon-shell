import QtQuick
import qs.services

// FaultlineBorders — the Faultline look is borderless across the whole shell: panels and popups (geometry.global.border),
// the focus / unfocused window frames (geometry.frame.*FrameMode) and Hyprland's own window border
// (hypr decoration.border_size). Hosted once by PenSurfaces.
// "On" means the whole look: layout.barStyle AND layout.skin are both "faultline". Changing either part, or applying
// another preset, turns it off. Then every value Faultline forced comes back: the exact value it replaced (an in-memory
// snapshot taken when it turned on) or, after a restart, the factory default. A value the user changed while Faultline
// was on is theirs and is left alone. When the change came from a preset (geometry replaced in the same tick), the
// preset's own geometry wins; the Hyprland border, which presets don't carry, is still restored.
// At start-up (once state has loaded) an active Faultline look is enforced, so older saved states also go borderless.
QtObject {
    id: root

    readonly property var lay: ShellState.layout || {}
    readonly property bool on: root.lay.barStyle === "faultline" && root.lay.skin === "faultline"
    // geometry paths Faultline forces, and their borderless value
    readonly property var forced: ({ "global.border": "none", "frame.activeFrameMode": "none", "frame.unfocusedFrameMode": "none" })
    property var saved: null                 // { "<geometry path>": value, hypr: border_size } that Faultline replaced
    property bool started: false
    // set when something else changes ShellState.geometry, cleared on the next event-loop turn: a preset replaces
    // geometry and layout in one synchronous call, so a look change that arrives while this is set came from a preset
    property bool geometryJustChanged: false
    property bool writing: false             // our own writes don't count

    function geo(path) {
        let o = ShellState.geometry || {}
        for (const k of path.split(".")) { if (o === null || typeof o !== "object") return undefined; o = o[k] }
        return o
    }
    function hyprBorder() {
        const d = (ShellState.hypr || {}).decoration || {}
        return d.border_size !== undefined ? Math.round(Number(d.border_size)) : Number(ShellState.defaultOf("hypr", "decoration.border_size") ?? 1)
    }

    function engage() {
        root.writing = true
        const snap = root.saved || {}
        for (const p in root.forced) {
            const v = root.geo(p)
            if (v === root.forced[p]) continue
            if (snap[p] === undefined) snap[p] = v
            ShellState.set("geometry", p, root.forced[p])
        }
        const hb = root.hyprBorder()
        if (hb !== 0) {
            if (snap.hypr === undefined) snap.hypr = hb
            Hypr.setHyprOption("decoration.border_size", 0)
        }
        root.saved = snap
        root.writing = false
    }
    function release(fromPreset) {
        root.writing = true
        const snap = root.saved || {}
        if (!fromPreset) {
            for (const p in root.forced) {
                if (root.geo(p) !== root.forced[p]) continue          // the user picked something else meanwhile
                const back = snap[p] !== undefined ? snap[p] : ShellState.defaultOf("geometry", p)
                if (back !== undefined && back !== root.forced[p]) ShellState.set("geometry", p, back)
            }
        }
        if (root.hyprBorder() === 0) {
            const hb = snap.hypr !== undefined ? snap.hypr : Number(ShellState.defaultOf("hypr", "decoration.border_size") ?? 1)
            if (hb !== 0) Hypr.setHyprOption("decoration.border_size", hb)
        }
        root.saved = null
        root.writing = false
    }

    property Connections watch: Connections {
        target: ShellState
        function onGeometryChanged() {
            if (root.writing) return
            root.geometryJustChanged = true
            Qt.callLater(() => { root.geometryJustChanged = false })
        }
    }
    onOnChanged: {
        if (!root.started) return
        if (root.on) root.engage()
        else root.release(root.geometryJustChanged)
    }
    readonly property bool ready: ShellState.bezelGapsReady
    onReadyChanged: root.start()
    Component.onCompleted: root.start()
    function start() {
        if (root.started || !root.ready) return
        root.started = true
        if (root.on) root.engage()
    }
}
