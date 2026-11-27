pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Hypr — dispatch helpers that work with both Hyprland config styles.
// Hyprland with a Lua config (hyprland.lua) treats `dispatch …` as Lua: `hl.dsp.focus({ workspace = 3 })`.
// Classic hyprlang configs use `dispatch workspace 3`.
Singleton {
    id: root
    property bool lua: false
    FileView {
        path: Quickshell.env("HOME") + "/.config/hypr/hyprland.lua"
        printErrors: false
        onLoaded: { root.lua = true; root.ensureLayerRules(); root.readBlur() }
        onLoadFailed: { root.lua = false; root.ensureLayerRules(); root.readBlur() }
    }

    // Set config options live. opts = { "general:gaps_out": 12, "decoration:rounding": 4 }.
    // Lua: one `hyprctl eval 'hl.config({ general = { gaps_out = 12 }, … })'`; classic: `hyprctl --batch keyword …`.
    function setOptions(opts) {
        if (lua) {
            const tree = {}
            for (const k in opts) {
                const parts = k.split(":"); let o = tree
                for (let i = 0; i < parts.length - 1; i++) o = o[parts[i]] = o[parts[i]] || {}
                o[parts[parts.length - 1]] = opts[k]
            }
            const toLua = v => typeof v === "object" ? "{ " + Object.keys(v).map(k => k + " = " + toLua(v[k])).join(", ") + " }"
                              : typeof v === "string" ? JSON.stringify(v) : String(v)
            proc.command = ["hyprctl", "eval", "hl.config(" + toLua(tree) + ")"]
        } else {
            proc.command = ["hyprctl", "--batch", Object.keys(opts).map(k => "keyword " + k + " " + opts[k]).join(" ; ")]
        }
        proc.running = true
    }
    Process { id: proc }

    // Blur behind Chameleon's own surfaces (bar, panels, drawers via blur_popups). Added live at startup,
    // nothing written to the user's config. Only visible when Hyprland blur is enabled (decoration:blur:enabled).
    function ensureLayerRules() {
        if (lua) {
            rules.command = ["hyprctl", "eval", "hl.layer_rule({ name = \"chameleon-blur\", match = { namespace = \"^chameleon-(bar|cfg|edit|inspector|toast)$\" }, blur = true, blur_popups = true, ignore_alpha = 0.05 })"]
        } else {
            rules.command = ["hyprctl", "--batch", "keyword layerrule blur, ^(chameleon-(bar|cfg|edit|inspector|toast))$ ; keyword layerrule ignorealpha 0.05, ^(chameleon-(bar|cfg|edit|inspector|toast))$ ; keyword layerrule blurpopups, ^(chameleon-bar)$"]
        }
        rules.running = true
    }
    Process { id: rules }
    property bool blurEnabled: false
    function readBlur() { blurQuery.running = true }
    Process {
        id: blurQuery
        command: ["hyprctl", "getoption", "decoration:blur:enabled", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { const j = JSON.parse(text); root.blurEnabled = (j.int !== undefined ? j.int : j.bool) ? true : false } catch (e) {} } }
    }
    function setBlur(on) { blurEnabled = on; setOptions({ "decoration:blur:enabled": on }) }

    // MAX HUD / docked-perimeter: windows stop short of the side rails / bottom strip.
    // Writes reserved margins atomically to chameleon-runtime.lua so hyprctl reload preserves them,
    // and cleanly restores savedGaps when turned off.
    property var savedGaps: null
    function hudGaps(on) {
        if (on) { gapsQuery.running = true }
        else if (savedGaps) {
            setOptions({ "general:gaps_out": savedGaps })
            persist({ "general:gaps_out": savedGaps })
            savedGaps = null
        }
    }
    Process {
        id: gapsQuery
        command: ["hyprctl", "getoption", "general:gaps_out", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let g = [12, 12, 12, 12]
                try { const j = JSON.parse(text); g = String(j.css || j.custom || j.int).trim().split(/\s+/).map(Number) } catch (e) {}
                if (g.length === 1) g = [g[0], g[0], g[0], g[0]]
                if (!root.savedGaps) root.savedGaps = { top: g[0], right: g[1], bottom: g[2], left: g[3] }
                const botMin = ShellState.bottomBarReservedHeight > 0 ? Math.max(g[2], 14) : Math.max(g[2], 22)
                const reserved = { top: g[0], right: Math.max(g[1], 28), bottom: botMin, left: Math.max(g[3], 28) }
                root.setOptions({ "general:gaps_out": reserved })
                root.persist({ "general:gaps_out": reserved })
            }
        }
    }

    // Convert a Qt.color to Hyprland "rgba(rrggbbaa)" string.
    function colorRgba(c, alphaOverride) {
        const hex2 = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0")
        const a = alphaOverride !== undefined ? alphaOverride : c.a
        return "rgba(" + hex2(c.r) + hex2(c.g) + hex2(c.b) + hex2(a) + ")"
    }

    // Persist options so they survive Hyprland reloads (geo-lidar hypr-apply.sh pattern, Lua flavour).
    // Values accumulate in ShellState.geometry.hyprPersist and are written atomically to a Chameleon-managed
    // file that hyprland.lua loads last: ~/.config/hypr/chameleon-runtime.lua. Classic configs: not written.
    // Pass undefined/null for a key to remove that override.
    function persist(opts) {
        const cur = Object.assign({}, (ShellState.geometry || {}).hyprPersist || {})
        for (const k in opts) {
            if (opts[k] === undefined || opts[k] === null) delete cur[k]
            else cur[k] = opts[k]
        }
        ShellState.set("geometry", "hyprPersist", cur)
        if (!lua) return
        const tree = {}
        for (const k in cur) {
            const parts = k.split(":"); let o = tree
            for (let i = 0; i < parts.length - 1; i++) o = o[parts[i]] = o[parts[i]] || {}
            o[parts[parts.length - 1]] = cur[k]
        }
        const toLua = v => typeof v === "object" ? "{ " + Object.keys(v).map(k => k + " = " + toLua(v[k])).join(", ") + " }"
                          : typeof v === "string" ? JSON.stringify(v) : String(v)
        runtimeFile.setText("-- Managed by Chameleon Shell (SYS.CFG → Hyprland). Rewritten on every change; edit there, not here.\n"
                            + "-- Loaded last by hyprland.lua; delete this file to drop the overrides.\n"
                            + "hl.config(" + toLua(tree) + ")\n")
    }
    FileView { id: runtimeFile; path: Quickshell.env("HOME") + "/.config/hypr/chameleon-runtime.lua"; atomicWrites: true; printErrors: false }

    // w: number, or a relative string like "e+1" / "e-1"
    function focusWorkspace(w) {
        if (lua) Hyprland.dispatch("hl.dsp.focus({ workspace = " + (typeof w === "number" ? w : JSON.stringify(String(w))) + " })")
        else Hyprland.dispatch("workspace " + w)
    }
}
