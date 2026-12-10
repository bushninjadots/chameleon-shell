.pragma library
// BorderFinish — border / bezel-finish rules shared by chassis, popups and the bezel plate (split from Geometry.js
// to keep that file under its ceiling). Pure functions, no imports.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// Two-tone hairline (inspiration brief #2; audit V-07 / WF-19): thin light borders get a dark keyline 1px past each
// side, drawn under the line, so the edge reads on cream wallpapers as well as dark ones (on dark ones it vanishes).
// Coloured / decorative borders (accent, glow, stepped, brackets) and the selected signal line already carry contrast.
function keyline(borderMode, borderSize, selected) {
    if (selected || !(borderSize > 0) || (borderMode !== "hairline" && borderMode !== "double-bevel")) return { width: 0, alpha: 0 }
    var w = borderSize + 1   // half a pixel of dark edge each side: holds on light wallpaper without reading as a thick border
    return { width: w, alpha: 0.55 }
}

// FR-12: the border a floating panel (HudFrame: launcher, notifications, toasts) draws for the preset's bar border, so
// every popup speaks one language with Bento / SYS.CFG: bevel stays bevel, brackets get a hairline chassis (HudFrame adds
// the brackets), coloured lines pass through, stepped never dents a panel
function panelBorder(barBorder) {
    if (barBorder === "double-bevel" || barBorder === "dashed" || barBorder === "glow" || barBorder === "accent") return barBorder
    return "hairline"
}

// FR-01: the bezel plate's finish. A fused/tabbed bar has no chassis of its own, so the plate wears the bar's fill,
// opacity and border; the bezel block's own keys win. Island-only borders (brackets, stepped, dashed) become a rim.
function bezelFinish(cfg, bar, shell) {
    cfg = cfg || {}; bar = bar || {}
    const pick = k => cfg[k] !== undefined && cfg[k] !== "" ? cfg[k] : bar[k]
    const border = pick("border") || "hairline"
    const op = Number(pick("opacity"))
    const width = Number(cfg.borderWidth !== undefined ? cfg.borderWidth : (bar.borderSize ?? 1))
    const colorMode = cfg.borderColorMode || (cfg.borderColor ? "override" : "shell")
    const shellAccent = shell && (shell.border === "accent" || shell.border === "glow")
    const shellColor = shell && (shell.borderColor || (shellAccent ? shell.accent || "decor" : "hairline"))
    const legacyColor = cfg.borderColor || bar.borderColor || ""
    const customColor = cfg.borderCustomColor || cfg.borderColor
    const rgb = /^#[0-9a-f]{6}$/i
    const borderColor = colorMode === "theme" ? cfg.borderThemeColor || (cfg.borderColor && !rgb.test(cfg.borderColor) ? cfg.borderColor : "hairline")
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

