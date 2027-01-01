.pragma library
.import "../../components/Geometry.js" as Geometry

// bar peek: is this section (left | center | right) always shown under the reveal mode? (moved from DynamicBar.qml)
function sectionPinned(mode, sec) {
    const pinned = { center: ["center"], left: ["left"], right: ["right"], "center-left": ["center", "left"],
                     "center-right": ["center", "right"], edges: ["left", "right"] }[mode]
    return !pinned || pinned.indexOf(sec) >= 0
}

// a bar that hides altogether and slides out when the pointer comes to its edge (BarAway.qml)
function hidesAway(cfg) { return ((cfg || {}).reveal || {}).mode === "none" && cfg.mode !== "ruler" }

function numberOr(value, fallback) {
    return value !== undefined && value !== null && Number.isFinite(Number(value)) ? Number(value) : fallback
}

function effectiveProfile(screenProfiles, outputName, logicalWidth, scale) {
    const raw = (screenProfiles && outputName && screenProfiles[outputName]) || {}
    const w = numberOr(logicalWidth, 1920)
    const s = numberOr(scale, 1)
    const fractional = s > 1 && Math.abs(s - Math.round(s)) > 0.01
    const narrow = w > 0 && w <= 1366
    const autoDensity = w > 0 && w < 640 ? "icon" : narrow ? "compact" : ""
    return Object.assign({ narrow: narrow, scale: s, fractionalScale: fractional, density: autoDensity }, raw)
}

function metrics(cfg, bottom, profile, merged) {
    const p = profile || {}
    const mode = cfg.mode || (bottom ? "off" : "normal")
    const ruler = bottom && mode === "ruler"
    const shape = bottom
        ? ({ dock: "full", notched: "notch", islands: "islands", frameless: "frameless" })[mode] || cfg.shape || "islands"
        : p.barShape || cfg.shape || "islands"
    const cutout = shape === "cutout"
    const pillOnly = shape === "pill-only"
    const pillMode = cutout || pillOnly
    const attach = merged ? "flush" : p.attach || cfg.attach || (shape === "full" ? "flush" : "floating")
    const single = !ruler && attach !== "center-flush" && ["pill", "notch", "full", "cutout"].includes(shape)
    const active = cfg.enabled !== false && p.enabled !== false && p.barEnabled !== false && (!bottom || mode !== "off")
    const configuredHeight = p.height !== undefined ? numberOr(p.height, 0) : numberOr(cfg.height, 0)
    const height = ruler ? Math.min(28, configuredHeight > 0 ? configuredHeight : 22)
        : bottom && mode === "dock" ? (configuredHeight >= 26 ? configuredHeight : 36)
        : (configuredHeight > 0 ? configuredHeight : (cutout ? 36 : 30))
    const defGaps = cutout ? 10 : 6
    const rawGaps = p.gapsOut !== undefined ? Math.max(0, numberOr(p.gapsOut, defGaps)) : Math.max(0, numberOr(cfg.gapsOut, defGaps))
    const inset = p.narrow && p.gapsOut === undefined ? Math.min(rawGaps, 4) : rawGaps
    return { mode, ruler, shape, attach, single, active, height, inset, density: p.density || "", cutout, pillOnly, pillMode }
}

function sectionModules(cfg, profile, sec) {
    if (profile && Array.isArray(profile[sec])) return profile[sec]
    return (cfg && Array.isArray(cfg[sec])) ? cfg[sec] : []
}
//   fused     the frame's band is the bar (one unibody plate; today's merged look)
//   tabs      thin rim; each island grows out of the rim's inner edge as a tab the bezel draws
//   floating  thin rim; the bar keeps its own islands, chassis and exclusive zone inside the frame
// Per-island override (moduleOverrides[key].frameAttach): inherit | tab | float | fused.
// A side bar's body width; 0 when it is off or empty (SideRailBar.barW). With every module in its notches the body between
// them may be as thin as a blade.
function railMin(cfg) {
    const has = function (k) { return ((cfg || {})[k] || []).length > 0 }
    return !["top", "center", "bottom"].some(has) && (cfg && cfg.notches || []).some(function (n) { return ((n || {}).modules || []).length > 0 }) ? 6 : 32
}
function railWidth(cfg) {
    if (!cfg || cfg.enabled === false) return 0
    const held = ["top", "center", "bottom", "notches"].some(function (k) { return (cfg[k] || []).length > 0 })
    return held ? Math.max(railMin(cfg), Math.min(72, numberOr(cfg.width, 38))) : 0
}
// how far a side bar's deepest notch reaches past the bar itself: windows keep clear of it, as they do of the top and bottom ones
function railBay(cfg) {
    if (!(railWidth(cfg) > 0)) return 0
    return (cfg.notches || []).reduce(function (m, n) { return Math.max(m, n && n.enabled !== false ? Math.max(0, numberOr(n.depth, 0)) : 0) }, 0)
}
// the corners of an island that touches the screen's edge: straight there, and with a slant (px, 40 at most) its free ones are cut long.
// wing: "left" and "right" touch the side of the screen too. A corner left out keeps the bar's own rounding
function wingCorners(wing, up, slant, height) {
    const flat = { radius: 0, chamfer: 0 }, s = Math.max(0, Math.min(40, numberOr(slant, 0)))
    const far = up ? "t" : "b", near = up ? "b" : "t", out = {}
    out[near + "l"] = flat; out[near + "r"] = flat
    ;["left", "right"].forEach(function (side) {
        if (wing === side) out[far + side[0]] = flat
        else if (s > 0) out[far + side[0]] = { radius: 0, run: s, rise: height }
    })
    return out
}
// a bar of three prism wings on the screen's edge: in the frame its edge bends round each wing, whichever of the two modes is set
function isWings(cfg, id) {
    const p = (cfg || {}).prism || {}
    return id === "top" && p.enabled === true && p.layout === "wings" && ((cfg.shape || "islands") === "islands")
}
// { x0, x1 } of a wing at the screen's edge, its height and slant, and how deep it reaches past the frame: the same line
// as the wing without a frame, from where it leaves the frame. The outer wings run on into the frame's side
function wingBay(wing, x0, x1, height, depth, slant) {
    const s = Math.max(0, Math.min(40, numberOr(slant, 0))), run = s * depth / Math.max(1, height)
    return { x0: x0 + (wing === "left" ? 0 : s - run), x1: x1 - (wing === "right" ? 0 : s - run), depth: depth, slope: run, radius: 0, wall: wing }
}
function frameMode(bezelCfg, bezelWidth, id) {
    if (!(bezelWidth > 0)) return "none"
    const m = (bezelCfg.frameModes || {})[id]
    if (m === "tabs" && (id === "left" || id === "right")) return "fused"      // a side bar has no tabs
    if (m === "fused" || m === "tabs" || m === "floating") return m
    return bezelCfg.mergeBarsWithBezel === false ? "floating" : "fused"
}

// the mode a bar really gets: nothing to join under a frameless one; wings bend the frame like tabs; a bar whose buttons sit
// in its notches keeps those notches, there are no islands to make tabs of
function barFrameMode(cfg, id, bezelCfg, bezelWidth) {
    const b = cfg || {}, m = frameMode(bezelCfg, bezelWidth, id), shape = id === "bottom" ? ({ notched: "notch", frameless: "frameless" })[b.mode] || b.shape : b.shape
    if (m === "none") return m
    if (hidesAway(b)) return "floating"                // it slides over the windows, and the frame lies under them
    if (id === "top" && shape === "frameless" || id === "bottom" && b.mode === "frameless") return "floating"
    if (m === "fused" && isWings(b, id)) return "tabs"
    if (m === "tabs" && shape === "notch" && (b.notches || []).some(function (n) { return ((n || {}).modules || []).length > 0 })) return "fused"
    return m
}

// How one island sits: resolves its override against the bar's mode.
function islandAttach(mode, override) {
    const a = (override || {}).frameAttach
    if (mode === "none") return "none"
    if (a === "float") return "float"
    if (a === "tab") return "tab"
    if (a === "fused" && mode === "fused") return "fused"
    return mode === "tabs" ? "tab" : mode === "fused" ? "fused" : "float"
}

function tabBaseDepth(cfg, bottom, bezelCfg) {
    const v = numberOr(bezelCfg.tabDepth, 0)
    return v > 0 ? Math.min(96, v) : metrics(cfg, bottom, {}, true).height
}

function ownsIsland(override) {
    const o = override || {}
    return o.split === true || Boolean(o.attach && o.attach !== "inherit")
}

function resolveAttach(cfg, id, mode, override, bezelCfg, profile) {
    const o = override || {}
    const bar = metrics(cfg, id === "bottom", profile || {}, mode === "fused" || mode === "tabs")
    const requested = o.frameAttach || "inherit"
    const own = !bar.single && ownsIsland(o)
    let reason = ""
    if (!bar.active) reason = "This bar is hidden."
    else if (bar.ruler) reason = "The ruler does not draw module islands."
    else if (mode === "none") reason = "Turn on the viewport bezel to use bezel placement."
    else if (requested !== "inherit" && bar.single) reason = "This bar is one piece. Use Islands for per-module bezel placement."
    else if (requested !== "inherit" && !own) reason = "This module is grouped. Split it to apply its own bezel placement."
    else if (requested === "fused" && mode !== "fused") reason = "Fused placement requires a fused bar."

    const effective = !bar.active || bar.ruler || (bar.single && mode !== "tabs")
        ? "none" : islandAttach(mode, own ? o : {})
    const base = tabBaseDepth(cfg, id === "bottom", bezelCfg)
    const depth = effective === "tab" ? Math.max(bar.height, numberOr(own ? o.tabDepth : undefined, base)) : 0
    const extendTo = own && o.tabExtend && o.tabExtend !== "off"
        ? Math.max(depth, numberOr(o.tabExtendTo, numberOr(bezelCfg.tabExtendTo, 0) || depth + 22)) : depth
    return { bar, requested, effective, own, reason, depth, extendTo }
}

function frameIslands(cfg, id, mode, bezelCfg, overrides, profile) {
    const base = resolveAttach(cfg, id, mode, {}, bezelCfg, profile)
    if (!base.bar.active || base.bar.ruler || base.bar.shape === "frameless" || mode === "none") return []
    const groups = ["left", "center", "right"]
    if (base.bar.single) return mode === "tabs" ? [base] : []
    const islands = []
    for (const section of groups) {
        let grouped = false
        for (const key of cfg[section] || []) {
            const o = overrides[id + "." + section + "." + key] || {}
            if (ownsIsland(o)) {
                islands.push(resolveAttach(cfg, id, mode, o, bezelCfg, profile))
                grouped = false
            } else if (!grouped) {
                islands.push(base)
                grouped = true
            }
        }
    }
    return islands
}

function tabRestDepth(cfg, id, mode, bezelCfg, overrides, profile) {
    return frameIslands(cfg, id, mode, bezelCfg, overrides, profile).reduce((max, island) => Math.max(max, island.depth), 0)
}

function tabReach(cfg, id, mode, bezelCfg, overrides, profile) {
    return frameIslands(cfg, id, mode, bezelCfg, overrides, profile)
        .filter(island => island.effective === "tab")
        .reduce((max, island) => Math.max(max, island.extendTo), 0)
}

// Tab shape → bay geometry the bezel cutout understands (slope = shoulder run, radius = fillet).
function tabBay(x0, x1, depth, shape) {
    const s = shape === "round" ? { slope: 0, radius: 8 } : shape === "square" ? { slope: 0, radius: 0 }
            : { slope: Math.min(8, depth * 0.4), radius: 0 }
    return { x0: x0, x1: x1, depth: depth, slope: s.slope, radius: s.radius }
}

function notches(cfg, bottom, bar) {
    if (!bar.active || !bar.single || bar.shape !== "notch") return []
    const configured = Array.isArray(cfg.notches) ? cfg.notches : [{}]
    return configured.map(n => {
        const depth = Math.max(0, numberOr(n.depth, 24))
        return Object.assign({}, n, {
            edge: bottom ? "bottom" : n.edge || "bottom",
            pos: numberOr(n.pos, 0.5), width: Math.max(0, numberOr(n.width, 260)), depth,
            slope: Math.max(0, numberOr(n.slope, depth)), radius: Math.max(0, numberOr(n.radius, 0))
        })
    })
}

// A section's modules as islands: a split module gets its own, the runs between them share one.
function clusters(keys, isSplit) {
    const out = []
    let grp = null
    for (const k of keys || []) {
        if (isSplit(k)) { grp = null; out.push({ split: true, key: k, keys: [k] }) }
        else {
            if (!grp) { grp = { split: false, key: "", keys: [] }; out.push(grp) }
            grp.keys.push(k)
        }
    }
    return out
}
// PILL means one bar with fully round ends. A cut corner, or a corner size set for this bar alone, still wins.
function roundEnds(shape, geometry, barId) {
    const g = geometry || {}, own = (g.bars && g.bars[barId]) || {}, all = g.global || {}
    const cut = own.chamferSize !== undefined ? own.chamferSize : all.chamferSize
    return shape === "pill" && !(Number(cut) > 0) && own.cornerRadius === undefined
}

function extent(cfg, id, bar, overrides) {
    if (!bar.active || bar.pillOnly) return 0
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
    if (!(rowWidth > 0 && boxWidth > 0) || motionModules.length) return 0
    const center = boxWidth / 2
    const edge = bottom ? "top" : "bottom"
    const liveBays = Geometry.normalizeNotches(boxWidth, live, edge, bottom)
    const baseBays = base === live ? liveBays : Geometry.normalizeNotches(boxWidth, base, edge, bottom)
    const occupied = (bays, bay) => (bays || []).some(src => {
        if (!Array.isArray(src.modules) || src.modules.length === 0) return false
        const cx = (Number(src.pos) > 1 ? Number(src.pos) : (Number(src.pos) || 0.5) * boxWidth)
        return cx >= bay.x0 - 4 && cx <= bay.x1 + 4
    })
    const fits = bay => !occupied(base, bay)
        && Math.abs((bay.x0 + bay.x1) / 2 - center) <= boxWidth * 0.05
        && center - rowWidth / 2 >= bay.x0 + bay.slope + bay.radius + 2
        && center + rowWidth / 2 <= bay.x1 - bay.slope - bay.radius - 2
    const depth = bays => {
        const best = bays.filter(fits).sort((a, b) =>
            Math.abs((a.x0 + a.x1) / 2 - center) - Math.abs((b.x0 + b.x1) / 2 - center))[0]
        return best ? best.depth : 0
    }
    return (bottom ? -1 : 1) * Math.round(Math.min(depth(liveBays), depth(baseBays)) / 2)
}

// Keep the center fixed until a side group reaches it. Only shift when the
// three measured groups can still fit between the available boundaries.
// where a bar's left/right section strips start (frames audit V-01): tabs clear the corner reach, fused bars start at
// the bar box, floating bars keep their inset plus the bezel rim
function stripInset(frameMode, merged, bezelBarX, inset, floatRim) {
    if (frameMode === "tabs") return bezelBarX + 24
    if (merged) return bezelBarX
    return inset + floatRim
}

// FR-02: where a floating bar sits inside the bezel: x clears the side rim, y clears its own edge's rim
function floatOffset(frameMode, bezelWidth, edgeRim) {
    return frameMode === "floating" ? { x: bezelWidth, y: edgeRim } : { x: 0, y: 0 }
}

function centerX(width, centerWidth, leftEnd, rightStart, gap) {
    const ideal = Math.round((width - centerWidth) / 2)
    const min = leftEnd + gap, max = rightStart - centerWidth - gap
    return min <= max ? Math.round(Math.max(min, Math.min(max, ideal))) : ideal
}

// FR-09: a split island placed in the frame (tab / fused) draws on the bezel surface, so its own fill / border / opacity
// overrides don't show; the inspector says so instead of ignoring them silently
function surfaceNote(placement, ov) {
    if (!placement || !placement.own || (placement.effective !== "tab" && placement.effective !== "fused")) return ""
    const o = ov || {}
    if (o.fill === undefined && o.border === undefined && o.opacity === undefined) return ""
    return (placement.effective === "tab" ? "Tab" : "Fused") + " islands use the bezel surface; fill, border and opacity overrides apply to floating islands."
}

// screen frame edges: top/bottom thickness (own "height", else the side width) and window spacing per axis
// (innerGapX sides, innerGapY top/bottom; the old single innerGap still applies to both)
function frameEdges(cfg, width) {
    cfg = cfg || {}
    var clampN = function (v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    var gap = numberOr(cfg.innerGap, 6)
    return {
        height: width > 0 ? (Number(cfg.height) > 0 ? clampN(Number(cfg.height), 2, 48) : width) : 0,
        gapX: clampN(numberOr(cfg.innerGapX, gap), 0, 32),
        gapY: clampN(numberOr(cfg.innerGapY, gap), 0, 32)
    }
}

// thickness of the frame's top/bottom rim: no bar or tabs → the frame height; a fused bar → at least the bar;
// a floating bar → a thin 4px rim so the bar floats over the plate
function rimFor(mode, barActive, barHeight, frameHeight) {
    if (!barActive || mode === "tabs") return frameHeight
    return mode === "fused" ? Math.max(frameHeight, barHeight) : Math.min(frameHeight, 4)
}
