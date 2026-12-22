.pragma library

// BezelFinish — the screen bezel plate's finish (ShellState.bezelFinish). Pure; tools/frames-check.mjs runs it in node:vm.
// Moved out of Geometry.js (2026-12-20) to keep that file under the components/ JS ceiling.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// FR-01: the bezel plate's finish. A fused/tabbed bar has no chassis of its own, so the plate wears the bar's fill,
// opacity and border; the bezel block's own keys win. Island-only borders (brackets, stepped, dashed) become a rim.
// win: { width } of the focused window's line. Given, the rim matches the windows' borders (colour and width) unless the
// bezel block chose another source; "shell" follows the bars' and cards' outline instead.
function bezelFinish(cfg, bar, shell, win) {
    cfg = cfg || {}; bar = bar || {}
    const pick = k => cfg[k] !== undefined && cfg[k] !== "" ? cfg[k] : bar[k]
    const border = pick("border") || "hairline"
    const op = Number(pick("opacity"))
    const colorMode = cfg.borderColorMode || (cfg.borderColor ? "override" : win ? "window" : "shell")
    const width = Number(colorMode === "window" && win ? win.width : cfg.borderWidth !== undefined ? cfg.borderWidth : (bar.borderSize ?? 1))
    const shellAccent = shell && (shell.border === "accent" || shell.border === "glow")
    const shellColor = shell && (shell.borderColor || (shellAccent ? shell.accent || "decor" : "rimLine"))
    const legacyColor = cfg.borderColor || bar.borderColor || ""
    const customColor = cfg.borderCustomColor || cfg.borderColor
    const rgb = /^#[0-9a-f]{6}$/i
    const borderColor = colorMode === "window" ? "window" : colorMode === "theme" ? cfg.borderThemeColor || (cfg.borderColor && !rgb.test(cfg.borderColor) ? cfg.borderColor : "hairline")
        : colorMode === "custom" ? (rgb.test(customColor) ? customColor : shellColor || "hairline")
        : colorMode === "shell" ? shellColor || legacyColor : legacyColor
    return {
        fill: pick("fill") || "solid",
        opacity: isFinite(op) && pick("opacity") !== undefined ? clamp(op, 0, 1) : 1,
        border: ["hairline", "double-bevel", "accent", "glow", "none"].indexOf(border) !== -1 ? border : "hairline",
        borderColor,
        borderWidth: isFinite(width) ? clamp(width, 1, 4) : 1,
        fillColor: cfg.fillColor || "",
        accent: pick("accent") || ""
    }
}
