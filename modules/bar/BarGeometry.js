.pragma library
.import "../../components/Geometry.js" as Geometry

function numberOr(value, fallback) {
    return value !== undefined && value !== null && Number.isFinite(Number(value)) ? Number(value) : fallback
}

function metrics(cfg, bottom, profile, merged) {
    const mode = cfg.mode || (bottom ? "off" : "normal")
    const ruler = bottom && mode === "ruler"
    const shape = bottom
        ? ({ dock: "full", notched: "notch", islands: "islands" })[mode] || cfg.shape || "islands"
        : profile.barShape || cfg.shape || "islands"
    const attach = merged ? "flush" : cfg.attach || (shape === "full" ? "flush" : "floating")
    const single = !ruler && attach !== "center-flush" && ["pill", "notch", "full"].includes(shape)
    const active = cfg.enabled !== false && (!bottom || mode !== "off")
    const configuredHeight = numberOr(cfg.height, 0)
    const height = ruler ? Math.min(28, configuredHeight > 0 ? configuredHeight : 22)
        : bottom && mode === "dock" ? (configuredHeight >= 26 ? configuredHeight : 36)
        : (configuredHeight > 0 ? configuredHeight : 30)
    return { mode, ruler, shape, attach, single, active, height, inset: Math.max(0, numberOr(cfg.gapsOut, 6)) }
}

function notches(cfg, bottom, bar) {
    if (!bar.active || !bar.single || bar.shape !== "notch") return []
    const configured = Array.isArray(cfg.notches) && cfg.notches.length ? cfg.notches : [{}]
    return configured.map(n => {
        const depth = Math.max(0, numberOr(n.depth, 24))
        return Object.assign({}, n, {
            edge: bottom ? "bottom" : n.edge || "bottom",
            pos: numberOr(n.pos, 0.5), width: Math.max(0, numberOr(n.width, 260)), depth,
            slope: Math.max(0, numberOr(n.slope, depth)), radius: Math.max(0, numberOr(n.radius, 0))
        })
    })
}

function extent(cfg, id, bar, overrides) {
    if (!bar.active) return 0
    if (bar.ruler) return Math.ceil(bar.height)
    const motion = cfg.notchMotion || {}
    const extension = Math.max(8, numberOr(motion.extendDepth, 22))
    const inset = bar.inset
    let extra = 0
    if (bar.single) {
        const bays = notches(cfg, id === "bottom", bar).filter(n => n.width > 0)
        // The container has a single depth budget even with bays on both edges.
        const depth = bays.reduce((max, n) => Math.max(max, n.depth), 0)
        extra = (bar.attach === "flush" ? 0 : inset) + depth
              + (bays.length && motion.behavior === "extend" ? extension : 0)
    } else {
        const notchExtra = inset + (motion.behavior === "extend" ? extension * 0.75
            : motion.behavior === "fold-in" ? extension * 0.6 : 0)
        for (const section of ["left", "center", "right"]) {
            for (const key of cfg[section] || []) {
                const override = overrides[id + "." + section + "." + key] || {}
                const attach = override.attach && override.attach !== "inherit" ? override.attach
                    : bar.attach === "center-flush" && section === "center" ? "notch" : bar.attach
                extra = Math.max(extra, attach === "notch" ? notchExtra : attach === "flush" ? 0 : inset)
            }
        }
    }
    return Math.ceil(bar.height + extra)
}

function centerSeat(live, base, motionModules, boxWidth, rowWidth, bottom) {
    if (!(rowWidth > 0 && boxWidth > 0) || motionModules.length
            || base.some(n => Array.isArray(n.modules) && n.modules.length)) return 0
    const center = boxWidth / 2
    const edge = bottom ? "top" : "bottom"
    const liveBays = Geometry.normalizeNotches(boxWidth, live, edge, bottom)
    const baseBays = base === live ? liveBays : Geometry.normalizeNotches(boxWidth, base, edge, bottom)
    const fits = bay => Math.abs((bay.x0 + bay.x1) / 2 - center) <= boxWidth * 0.05
        && center - rowWidth / 2 >= bay.x0 + bay.slope + bay.radius + 2
        && center + rowWidth / 2 <= bay.x1 - bay.slope - bay.radius - 2
    const depth = bays => {
        const best = bays.filter(fits).sort((a, b) =>
            Math.abs((a.x0 + a.x1) / 2 - center) - Math.abs((b.x0 + b.x1) / 2 - center))[0]
        return best ? best.depth : 0
    }
    return (bottom ? -1 : 1) * Math.floor(Math.min(depth(liveBays), depth(baseBays))) / 2
}
