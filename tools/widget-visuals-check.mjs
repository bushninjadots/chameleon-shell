#!/usr/bin/env node
// widget-visuals-check — executable registry-driven compatibility tests for the desktop widget Visual axis.
// Plan: docs/superpowers/plans/2026-12-19-widget-visuals.md
// Fixtures: tools/fixtures/widget-visuals/{registry,state,rotation}.json
//
// Pure Node / vm checks only (no live UI, no runtime edits, no commits). The baseline matrix is derived from
// services/widgets/WidgetLayoutMath.js so it recalculates as layouts land. Pass --strict to fail on pending coverage.
import { existsSync, readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const fixtureDir = join(root, "tools/fixtures/widget-visuals")
const reg = readJson("registry.json")
const stateFx = readJson("state.json")
const rot = readJson("rotation.json")
const strict = process.argv.includes("--strict") || process.env.WIDGET_VISUALS_STRICT === "1"

function readJson(name) { return JSON.parse(readFileSync(join(fixtureDir, name), "utf8")) }
const clone = v => JSON.parse(JSON.stringify(v))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
function deepFreeze(o) {
    if (o && typeof o === "object" && !Object.isFrozen(o)) {
        Object.freeze(o)
        for (const k of Object.keys(o)) deepFreeze(o[k])
    }
    return o
}
function loadLib(rel) {
    const sandbox = { Math, String, Number, Array, Object, Date, NaN, isFinite, JSON, RegExp, console }
    const builtins = new Set(Object.keys(sandbox))
    vm.createContext(sandbox)
    vm.runInContext(stripQs(readFileSync(join(root, rel), "utf8")), sandbox, { filename: rel })
    const out = {}
    for (const k of Object.keys(sandbox)) if (!builtins.has(k)) out[k] = sandbox[k]
    return out
}
const WM = loadLib("services/widgets/WidgetLayoutMath.js")
const visualPath = "services/widgets/WidgetVisuals.js"
const WV = existsSync(join(root, visualPath)) ? loadLib(visualPath) : null
const Contrast = loadLib("services/theme/Contrast.js")

const passed = []
const failed = []
const pending = []
function ok(cond, name, detail) {
    if (!cond) throw new Error(name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
}
function check(name, fn) {
    try { fn(); passed.push(name) } catch (e) { failed.push({ name, error: e.message }) }
}
function notePending(name, reason) { pending.push({ name, reason }) }

function deriveLayouts() {
    const out = []
    for (const type of Object.keys(WM.CATALOG)) {
        const styles = WM.stylesFor(type)
        if (!styles.length) out.push({ type, layout: "" })
        else for (const layout of styles) out.push({ type, layout })
    }
    return out
}
const layouts = deriveLayouts()
const layoutKey = l => `${l.type}:${l.layout}`
const bounds = { x: 0, y: 0, w: 3840, h: 2160 }
const baseWidget = stateFx.baseWidget
const sibling = stateFx.sibling

// ---------------------------------------------------------------------------------------------------------------
// 1. Current registry: retained identifiers, derived matrix, tones/fills, sizes.
// ---------------------------------------------------------------------------------------------------------------
check("current registry derives the retained layout baseline", () => {
    const retained = []
    const legacyEmpty = new Set(reg.legacyEmptyStyles || [])
    for (const [type, ids] of Object.entries(reg.retainedLayouts)) for (const id of ids) retained.push(`${type}:${id}`)
    const present = new Set(layouts.map(layoutKey))
    ok(layouts.length === reg.baselineLayoutCount, "layout count", { got: layouts.length, want: reg.baselineLayoutCount })
    ok(present.size === layouts.length, "duplicate layout identifiers", layouts.length - present.size)
    ok(retained.length === reg.baselineLayoutCount, "retained fixture count", { got: retained.length, want: reg.baselineLayoutCount })
    ok(retained.every(key => present.has(key)), "retained layout identifier missing",
        retained.filter(key => !present.has(key)))
    ok([...present].every(key => retained.includes(key)), "derived layout missing from retained fixture",
        [...present].filter(key => !retained.includes(key)))
    ok(reg.baselineCombinationCount === reg.baselineLayoutCount * reg.visuals.length * reg.fills.length * reg.tones.length,
        "baselineCombinationCount disagrees with axes", {
            got: reg.baselineCombinationCount,
            want: reg.baselineLayoutCount * reg.visuals.length * reg.fills.length * reg.tones.length
        })
    for (const l of layouts) {
        const spec = WM.specFor(l.type)
        const styles = WM.stylesFor(l.type)
        if (l.layout) ok(styles.includes(l.layout), `${layoutKey(l)} not in stylesFor(${l.type})`)
        else ok(styles.length === 0, `${layoutKey(l)} implicit layout but stylesFor is non-empty`)
        const defaultStyle = WM.defaultStyle(l.type)
        if (!l.layout) ok(defaultStyle === "", `${l.type} implicit defaultStyle`, defaultStyle)
        else ok(styles.includes(defaultStyle) || (legacyEmpty.has(l.type) && defaultStyle === ""),
            `${l.type} defaultStyle invalid`, defaultStyle)
        const sz = WM.suggestedSizeFor(l.type, l.layout)
        ok(sz.w >= spec.minW && sz.w <= spec.maxW && sz.h >= spec.minH && sz.h <= spec.maxH,
            `${layoutKey(l)} suggested size outside spec`, sz)
    }
})

check("tones and fills match the plan fixture", () => {
    ok(JSON.stringify(WM.TONES) === JSON.stringify(reg.tones), "TONES", WM.TONES)
    ok(JSON.stringify(WM.FILLS) === JSON.stringify(reg.fills), "FILLS", WM.FILLS)
})

// ---------------------------------------------------------------------------------------------------------------
// 2. Visual resolver registry + capabilities (when services/widgets/WidgetVisuals.js exists).
// ---------------------------------------------------------------------------------------------------------------
if (!WV) {
    notePending("Visual resolver compatibility matrix", visualPath + " does not exist yet")
} else {
    check("visual registry exposes the 11 stable visuals and independent control values", () => {
        ok(JSON.stringify(WV.VISUALS) === JSON.stringify(reg.visuals), "VISUALS", WV.VISUALS)
        ok(JSON.stringify(WV.TYPE_SCALES) === JSON.stringify(reg.controlValues.typeScale), "TYPE_SCALES", WV.TYPE_SCALES)
        ok(JSON.stringify(WV.MOTIONS) === JSON.stringify(reg.controlValues.motion), "MOTIONS", WV.MOTIONS)
        ok(JSON.stringify(WV.DETAILS) === JSON.stringify(reg.controlValues.detail), "DETAILS", WV.DETAILS)
        ok(JSON.stringify(WV.DEFAULTS) === JSON.stringify(reg.controlDefaults), "DEFAULTS", WV.DEFAULTS)
        ok(JSON.stringify(Object.keys(WV.EFFECTS).sort()) === JSON.stringify(reg.visuals.slice().sort()), "EFFECTS keys", Object.keys(WV.EFFECTS))
        for (const id of reg.visuals) ok(Array.isArray(WV.EFFECTS[id]), "EFFECTS array for " + id)
        for (const id of ["original", "stencil", "technical", "halftone", "editorial", "wireframe", "brutalist"]) {
            ok(WV.EFFECTS[id].length === 0, id + " must be static-only")
        }
    })

    check("WidgetVisuals.matrix(WM) equals registry-derived layouts", () => {
        const matrix = WV.matrix(WM)
        ok(matrix.length === layouts.length, "matrix length", matrix.length)
        for (let i = 0; i < layouts.length; i++) {
            ok(matrix[i].type === layouts[i].type && matrix[i].layout === layouts[i].layout,
                "matrix mismatch at " + i, { got: matrix[i], want: layouts[i] })
        }
        ok(new Set(matrix.map(m => `${m.type}:${m.layout}`)).size === matrix.length, "matrix duplicates")
    })

    check("resolveVisual defaults, unknown values, allowed values and input immutability", () => {
        const defaults = reg.controlDefaults
        for (const input of [null, undefined, {}]) {
            const r = WV.resolveVisual(input)
            ok(JSON.stringify(r) === JSON.stringify(defaults), "defaults for " + String(input), r)
        }
        for (const field of Object.keys(defaults)) {
            const src = clone(baseWidget)
            src[field] = reg.unknown[field]
            const before = JSON.stringify(src)
            const r = WV.resolveVisual(deepFreeze(src))
            ok(r[field] === defaults[field], "unknown " + field + " resolves to default", r)
            ok(JSON.stringify(src) === before, "resolveVisual mutated " + field + " input")
            for (const allowed of [defaults[field], ...(reg.controlValues[field] || [])]) {
                const s2 = clone(baseWidget); s2[field] = allowed
                const r2 = WV.resolveVisual(s2)
                for (const k of Object.keys(defaults)) {
                    if (k === field) ok(r2[k] === allowed, `${field}=${allowed} preserved`, r2[k])
                    else ok(r2[k] === defaults[k], `${field} patch leaked into ${k}`, r2[k])
                }
            }
        }
        const full = clone(baseWidget)
        full.visual = "stencil"; full.typeScale = "prominent"; full.motion = "subtle"; full.detail = "high"
        const before = JSON.stringify(full)
        const r = WV.resolveVisual(deepFreeze(full))
        ok(r.visual === "stencil" && r.typeScale === "prominent" && r.motion === "subtle" && r.detail === "high", "allowed fields", r)
        ok(JSON.stringify(full) === before, "resolveVisual mutated stored widget")
    })

    check("visual patch is single-field and rejects unknown values", () => {
        for (const v of reg.visuals) {
            const p = WV.patch("visual", v)
            ok(p && Object.keys(p).length === 1 && p.visual === v, "patch visual " + v, p)
            ok(WV.patch("visual", reg.unknown.visual) === null, "unknown visual patch accepted")
        }
        for (const [field, values] of Object.entries(reg.controlValues)) {
            for (const value of values) {
                const p = WV.patch(field, value)
                ok(p && Object.keys(p).length === 1 && p[field] === value, `patch ${field}=${value}`, p)
            }
            ok(WV.patch(field, "bogus") === null, "unknown " + field + " patch accepted")
        }
        ok(WV.patch("nope", "x") === null, "unknown field patch accepted")
    })

    check("capabilities expose static form, compact variant and clamp every layout × visual", () => {
        let n = 0
        for (const l of layouts) {
            const spec = WM.specFor(l.type)
            for (const v of reg.visuals) {
                const cap = WV.capabilities(l.type, l.layout, v, spec)
                ok(cap.type === l.type && cap.layout === l.layout && cap.visual === v, "capability identity", cap)
                ok(cap.staticForm === true, "static form must always exist", { l, v })
                ok(JSON.stringify(cap.effects) === JSON.stringify(WV.EFFECTS[v]), "capability effects", cap)
                ok(cap.compactBelow.w === Math.round(spec.minW * 1.25) && cap.compactBelow.h === Math.round(spec.minH * 1.25),
                    "compactBelow", cap.compactBelow)
                ok(cap.compactVariant === (v === "original" ? "" : v + "-compact"), "compactVariant", cap.compactVariant)
                n++
            }
        }
        ok(n === layouts.length * reg.visuals.length, "capability count", n)
        const unknown = WV.capabilities("clock", "orb", reg.unknown.visual, WM.specFor("clock"))
        ok(unknown.visual === "original" && unknown.staticForm === true, "unknown visual capability fallback", unknown)
    })

    freeVisualMatrix()
}

function freeVisualMatrix() {
    check("full registry matrix: layouts × visuals × fills × tones, rotated axes, isolation and policy", () => {
        const axes = [
            ["size", rot.sizes],
            ["palette", rot.palettes],
            ["wallpaper", rot.wallpapers],
            ["opacity", rot.opacityEndpoints],
            ["motion", rot.motions],
            ["reducedMotion", rot.reducedMotion],
            ["renderer", rot.renderers],
            ["displayScale", rot.displayScales],
            ["detail", rot.details],
            ["typeScale", rot.typeScales]
        ]
        const coverage = Object.fromEntries(axes.map(([name]) => [name, new Set()]))
        const axisAt = (i, ai) => {
            const [name, values] = axes[ai]
            const val = values[(i + ai * 7) % values.length]
            coverage[name].add(val)
            return val
        }
        const total = layouts.length * reg.visuals.length * reg.fills.length * reg.tones.length
        ok(total >= reg.baselineCombinationCount, "combination count below baseline", total)
        const seen = new Set()
        let i = 0
        for (const l of layouts) {
            const spec = WM.specFor(l.type)
            const def = WM.suggestedSizeFor(l.type, l.layout)
            for (let vi = 0; vi < reg.visuals.length; vi++) {
                const v = reg.visuals[vi]
                for (const fill of reg.fills) {
                    for (const tone of reg.tones) {
                        const combo = `${layoutKey(l)}|${v}|${fill}|${tone}`
                        ok(!seen.has(combo), "duplicate combo " + combo)
                        seen.add(combo)
                        const sizeMode = axisAt(i, 0)
                        axisAt(i, 1); axisAt(i, 2) // palette + wallpaper rotation (used by render fixture)
                        const opacity = axisAt(i, 3)
                        const motion = axisAt(i, 4)
                        const reducedMotion = axisAt(i, 5)
                        const renderer = axisAt(i, 6)
                        axisAt(i, 7) // display scale rotation (logical sizes stay constant)
                        const detail = axisAt(i, 8)
                        const typeScale = axisAt(i, 9)
                        const size = sizeMode === "min" ? { w: spec.minW, h: spec.minH }
                            : sizeMode === "max" ? { w: spec.maxW, h: spec.maxH }
                            : { w: def.w, h: def.h }
                        const widget = {
                            id: "w_matrix_" + i, type: l.type, style: l.layout, tone, fill, opacity,
                            x: 32 + (i % 7) * 16, y: 64 + (i % 5) * 16, w: size.w, h: size.h,
                            visual: v, typeScale, motion, detail
                        }
                        const widgetBefore = JSON.stringify(widget)
                        const env = {
                            reducedMotion, software: renderer === "software", w: size.w, h: size.h,
                            minW: spec.minW, minH: spec.minH, failed: []
                        }
                        const res = WV.resolve(deepFreeze(widget), env)
                        ok(res.visual === v && res.saved === v, "resolve visual", { combo, res })
                        ok(res.typeScale === typeScale && res.motion === motion && res.detail === detail, "resolve controls", { combo, res })
                        const expectedCompact = detail === "low" || size.w < spec.minW * 1.25 || size.h < spec.minH * 1.25
                        const expectedMotionOn = !reducedMotion && motion !== "off"
                        const expectedEffects = renderer !== "software" && !reducedMotion && motion !== "off"
                            && !expectedCompact && detail !== "low" && WV.EFFECTS[v].length > 0
                        ok(res.compact === expectedCompact, "compact policy", { combo, sizeMode, res, expectedCompact })
                        ok(res.motionOn === expectedMotionOn, "motion policy", { combo, res, expectedMotionOn })
                        ok(res.effects === expectedEffects, "effect policy", { combo, renderer, reducedMotion, motion, detail, sizeMode, res, expectedEffects })
                        ok(res.fallback === "", "unexpected fallback", { combo, res })
                        ok(JSON.stringify(widget) === widgetBefore, "resolve mutated widget", combo)

                        // Visual-only patch must not change any sibling field, geometry, fill, tone, opacity or other widget.
                        const nextVisual = reg.visuals[(vi + 3) % reg.visuals.length]
                        const patch = WV.patch("visual", nextVisual)
                        const other = Object.assign({}, clone(sibling), { role: "sibling" })
                        const frozen = deepFreeze([clone(widget), clone(other)])
                        const frozenBefore = JSON.stringify(frozen)
                        const out = WM.updateWidget(frozen, widget.id, patch, bounds)
                        ok(JSON.stringify(frozen) === frozenBefore, "updateWidget mutated input list", combo)
                        ok(JSON.stringify(out[1]) === JSON.stringify(other), "updateWidget changed sibling", combo)
                        const changed = out[0]
                        ok(changed.visual === nextVisual, "visual patch not applied", combo)
                        for (const key of ["id", "type", "style", "tone", "fill", "opacity", "x", "y", "w", "h", "typeScale", "motion", "detail"]) {
                            ok(changed[key] === widget[key], `visual patch leaked into ${key}`, { combo, got: changed[key], want: widget[key] })
                        }
                        const beforeResolve = JSON.stringify(widget)
                        const resolvedAgain = WV.resolveVisual(deepFreeze(widget))
                        ok(resolvedAgain.visual === v, "resolveVisual after isolation", combo)
                        ok(JSON.stringify(widget) === beforeResolve, "isolation resolve mutated widget", combo)
                        i++
                    }
                }
            }
        }
        ok(i === total, "matrix iterations", { i, total })
        for (const [name, values] of axes) {
            for (const value of values) ok(coverage[name].has(value), `rotation axis ${name} never covered ${JSON.stringify(value)}`)
        }
    })
}

// ---------------------------------------------------------------------------------------------------------------
// 3. Fallback behavior: unknown values/types/presets/ids, failed visual, empty style preservation.
// ---------------------------------------------------------------------------------------------------------------
check("current registry fallbacks: unknown type/preset/id and empty style", () => {
    const fallbackWidget = WM.addWidget([], stateFx.fallback.unknownType, bounds, "w_fallback")[0]
    ok(fallbackWidget.type === "clock" && fallbackWidget.style === "orb", "unknown type falls back to clock", fallbackWidget)
    ok(WM.applyPreset(stateFx.fallback.unknownPreset, bounds) === null, "unknown preset accepted")
    const list = deepFreeze([clone(baseWidget)])
    const before = JSON.stringify(list)
    const after = WM.updateWidget(list, stateFx.fallback.unknownId, { fill: "solid" }, bounds)
    ok(JSON.stringify(after) === before, "unknown id update changed list", after)
    const media = WM.addWidget([], stateFx.fallback.emptyStyleLayout, bounds, "w_media")[0]
    ok(media.type === stateFx.fallback.emptyStyleLayout && media.style === "", "empty default style not preserved", media)
    const patched = WM.updateWidget([clone(media)], "w_media", { visual: "stencil" }, bounds)[0]
    ok(patched.style === "", "visual patch rewrote empty default style", patched)
    ok(WM.clampRect({}, bounds, WM.specFor("clock")).w === WM.CATALOG.clock.w, "clampRect missing rect fallback")
})

check("legacy empty styles resolve to the first named layout without rewriting saved data", () => {
    const legacy = reg.legacyEmptyStyles
    ok(Array.isArray(legacy) && legacy.length > 0, "legacyEmptyStyles fixture missing")
    for (const type of legacy) {
        const styles = WM.stylesFor(type)
        ok(styles.length > 0, `${type} should now have named layouts`, styles)
        ok(WM.defaultStyle(type) === "", `${type} must keep "" as its stored default`, WM.defaultStyle(type))
        const w = WM.addWidget([], type, bounds, "w_legacy_" + type)[0]
        ok(w.type === type && w.style === "", `${type} addWidget did not preserve empty style`, w)
        for (const value of ["", undefined, "unknown-layout", ...styles]) {
            const expected = styles.includes(value) ? value : styles[0]
            ok(WM.displayStyle(type, value) === expected, type + " editor displays " + expected, value)
        }
        const emptySize = WM.suggestedSizeFor(type, "")
        const firstSize = WM.suggestedSizeFor(type, styles[0])
        ok(emptySize.w === firstSize.w && emptySize.h === firstSize.h,
            `${type} empty style size must match first named layout ${styles[0]}`, { emptySize, firstSize })
        const nextVisual = WV ? WV.patch("visual", "stencil") : { fill: "solid" }
        const patched = WM.updateWidget([clone(w)], w.id, nextVisual, bounds)[0]
        ok(patched.style === "", `${type} visual patch rewrote legacy empty style`, patched)
        ok(patched.id === w.id && patched.type === w.type && patched.x === w.x && patched.y === w.y
            && patched.w === w.w && patched.h === w.h && patched.opacity === w.opacity,
            `${type} legacy patch changed unrelated fields`, patched)
        if (WV) {
            const r = WV.resolveVisual(patched)
            ok(r.visual === "stencil", `${type} legacy empty style broke visual resolution`, r)
        }
    }
    const allTypes = Object.keys(WM.CATALOG)
    for (const type of allTypes) {
        const styles = WM.stylesFor(type)
        const def = WM.defaultStyle(type)
        if (legacy.includes(type)) continue
        if (styles.length > 0) ok(styles.includes(def), `${type} defaultStyle must be a named layout`, { def, styles })
        else ok(def === "", `${type} implicit layout must keep empty defaultStyle`, def)
    }
})

if (WV) {
    check("visual resolver fallback: unknown values safe, failed visual -> Original with diagnostic", () => {
        for (const field of Object.keys(reg.controlDefaults)) {
            const src = { [field]: reg.unknown[field] }
            const before = JSON.stringify(src)
            const r = WV.resolveVisual(src)
            ok(r[field] === reg.controlDefaults[field], "unknown " + field + " fallback", r)
            ok(JSON.stringify(src) === before, "unknown " + field + " rewritten in place")
            ok(WV.patch(field, reg.unknown[field]) === null, "unknown " + field + " patched")
        }
        for (const v of reg.visuals) {
            const saved = { visual: v, typeScale: "inherit", motion: "inherit", detail: "auto" }
            const before = JSON.stringify(saved)
            const r = WV.resolve(deepFreeze(saved), { failed: [v], w: 368, h: 208, minW: 240, minH: 130 })
            ok(r.visual === "original" && r.saved === v, "failed visual must resolve to Original preserving saved", { v, r })
            ok(typeof r.fallback === "string" && r.fallback.includes(v) && /original/i.test(r.fallback),
                "failed visual diagnostic", { v, fallback: r.fallback })
            ok(JSON.stringify(saved) === before, "failed visual mutated saved choice")
            const other = WV.resolve({ visual: "stencil" }, { failed: [v], w: 300, h: 150, minW: 100, minH: 100 })
            if (v !== "stencil") ok(other.visual === "stencil" && other.fallback === "", "unrelated failure affected stencil", { v, other })
        }
        const missing = WV.resolve(null, {})
        ok(missing.visual === "original" && missing.saved === "original" && missing.typeScale === "inherit"
            && missing.motion === "inherit" && missing.detail === "auto", "resolve(null) defaults", missing)
    })
}

// ---------------------------------------------------------------------------------------------------------------
// 4. State isolation: opacity/fill/tone/style/sibling/duplicate/preset separation.
// ---------------------------------------------------------------------------------------------------------------
check("fill, tone and visual patches preserve opacity endpoints, geometry and siblings across all layouts", () => {
    for (const l of layouts) {
        const spec = WM.specFor(l.type)
        const sz = WM.suggestedSizeFor(l.type, l.layout)
        for (const opacity of stateFx.opacityValues) for (const fill of reg.fills) {
            const w = {
                id: "w_" + l.type + "_" + fill, type: l.type, style: l.layout, tone: "prism", fill, opacity,
                x: 64, y: 96, w: sz.w, h: sz.h, visual: "original"
            }
            const sib = clone(sibling)
            const frozen = deepFreeze([clone(w), clone(sib)])
            const before = JSON.stringify(frozen)
            for (const nextFill of reg.fills) {
                const out = WM.updateWidget(frozen, w.id, { fill: nextFill }, bounds)
                ok(JSON.stringify(frozen) === before, "input mutated on fill patch")
                ok(JSON.stringify(out[1]) === JSON.stringify(sib), "sibling changed on fill patch")
                ok(out[0].fill === nextFill && out[0].opacity === opacity, "fill patch changed opacity", out[0])
                for (const key of ["id", "type", "style", "tone", "x", "y", "w", "h", "visual"]) {
                    ok(out[0][key] === w[key], `fill patch changed ${key}`, { l, out: out[0], w })
                }
                const restored = WM.updateWidget(out, w.id, { fill }, bounds)
                ok(restored[0].fill === fill && restored[0].opacity === opacity, "fill restore changed opacity", restored[0])
            }
            for (const tone of reg.tones) {
                const out = WM.updateWidget(frozen, w.id, { tone }, bounds)
                ok(out[0].tone === tone && out[0].opacity === opacity && out[0].fill === fill && out[0].style === l.layout,
                    "tone patch leaked into another field", out[0])
                ok(JSON.stringify(out[1]) === JSON.stringify(sib), "sibling changed on tone patch")
            }
        }
        // Frame size rotation: min/default/max exact values survive clampRect untouched.
        for (const rect of [
            { x: 0, y: 0, w: spec.minW, h: spec.minH },
            { x: 16, y: 16, w: sz.w, h: sz.h },
            { x: 0, y: 0, w: spec.maxW, h: spec.maxH }
        ]) {
            const out = WM.clampRect(rect, bounds, spec)
            // the visualiser's maxW (10000) means "the full desktop": the screen is its real limit
            ok(out.w === Math.min(rect.w, bounds.w) && out.h === rect.h, `${layoutKey(l)} size rotated changed`, { rect, out })
        }
    }
})

check("frameless keeps the saved opacity and restores it exactly for every fill transition", () => {
    for (const tr of stateFx.opacityTransitions) {
        const w = Object.assign(clone(baseWidget), { fill: tr.from, opacity: tr.opacity })
        const frozen = deepFreeze([w, clone(sibling)])
        const to = WM.updateWidget(frozen, w.id, { fill: tr.to }, bounds)
        ok(to[0].fill === tr.to && to[0].opacity === tr.opacity, "frameless transition altered opacity", { tr, got: to[0] })
        ok(JSON.stringify(to[1]) === JSON.stringify(sibling), "transition altered sibling")
        const back = WM.updateWidget(to, w.id, { fill: tr.from }, bounds)
        ok(back[0].fill === tr.from && back[0].opacity === tr.opacity, "opacity not restored exactly", { tr, got: back[0] })
        for (const key of ["id", "type", "style", "tone", "x", "y", "w", "h"]) ok(back[0][key] === w[key], "transition changed " + key)
    }
})

check("duplicate widgets with the same layout stay independent", () => {
    const dup = deepFreeze(clone(stateFx.duplicateWidgets))
    const before = JSON.stringify(dup)
    if (WV) {
        const patched = WM.updateWidget(dup, "w_clock_a", WV.patch("visual", "particle"), bounds)
        ok(JSON.stringify(dup) === before, "duplicate update mutated input")
        ok(patched[0].visual === "particle" && patched[0].style === "editorial", "duplicate A visual changed", patched[0])
        ok(JSON.stringify(patched[1]) === JSON.stringify(stateFx.duplicateWidgets[1]), "duplicate B changed", patched[1])
        for (const key of ["tone", "fill", "opacity", "x", "y", "w", "h"]) ok(patched[1][key] === stateFx.duplicateWidgets[1][key], "duplicate B field " + key)
    } else {
        const patched = WM.updateWidget(dup, "w_clock_a", { fill: "solid" }, bounds)
        ok(patched[1].fill === "frameless" && patched[1].opacity === 0.25, "duplicate B changed")
    }
})

check("presets and separate display lists do not share mutable state", () => {
    for (const pid of WM.PRESETS) {
        const a = WM.applyPreset(pid, bounds)
        const b = WM.applyPreset(pid, bounds)
        ok(Array.isArray(a) && a.length > 0, "preset empty " + pid)
        ok(JSON.stringify(a) === JSON.stringify(b), "preset non-deterministic " + pid)
        ok(a !== b && a[0] !== b[0], "preset shares array/object identity " + pid)
        if (WV) for (const w of a) {
            const r = WV.resolveVisual(w)
            ok(r.visual === "original" && r.typeScale === "inherit" && r.motion === "inherit" && r.detail === "auto",
                "preset missing visual defaults " + pid, r)
        }
        const patched = WM.updateWidget(a, a[0].id, WV ? WV.patch("visual", "wireframe") : { fill: "solid" }, bounds)
        ok(JSON.stringify(b) === JSON.stringify(WM.applyPreset(pid, bounds)), "updating preset copy mutated second copy")
        ok(patched.length === a.length, "preset widget count changed")
    }
})

// ---------------------------------------------------------------------------------------------------------------
// 5. Transparency: foreground-only adaptation, zero added backing, contrast floors on fixture wallpapers.
// ---------------------------------------------------------------------------------------------------------------
const hex = h => ({
    r: parseInt(h.slice(1, 3), 16) / 255,
    g: parseInt(h.slice(3, 5), 16) / 255,
    b: parseInt(h.slice(5, 7), 16) / 255
})
const theme = Object.fromEntries(Object.entries(stateFx.transparency.themeColors).map(([k, v]) => [k, hex(v)]))
const grayLinear = l => {
    const v = l <= 0.0031308 ? 12.92 * l : 1.055 * Math.pow(l, 1 / 2.4) - 0.055
    const c = Math.max(0, Math.min(1, v))
    return { r: c, g: c, b: c }
}

check("frameless and translucent fills add no veil, scrim or alpha override", () => {
    ok(typeof Contrast.foregroundPlan === "function", "Contrast.foregroundPlan missing")
    const tr = stateFx.transparency
    for (const wp of tr.wallpapers) {
        const fills = [
            { name: "frameless", fill: { r: theme.base.r, g: theme.base.g, b: theme.base.b, a: 0 } },
            ...[0, 0.35, 0.88, 1].map(a => ({ name: "glass@" + a, fill: { r: theme.base.r, g: theme.base.g, b: theme.base.b, a } }))
        ]
        for (const { name, fill } of fills) {
            const fillBefore = JSON.stringify(fill)
            const plan = Contrast.foregroundPlan(wp, theme.text, theme.base, fill)
            ok(JSON.stringify(fill) === fillBefore, "foregroundPlan mutated fill opacity")
            ok(!Object.prototype.hasOwnProperty.call(plan, "veil") && !Object.prototype.hasOwnProperty.call(plan, "alpha"),
                "foregroundPlan must not expose a veil/alpha backing", { wp: wp.name, name, plan })
            ok(plan.ink && (plan.ink === theme.text || plan.ink === theme.base), "ink must be theme text or base", plan)
            const bLo = Contrast.blend(fill, fill.a, grayLinear(Math.min(wp.lo, wp.hi)))
            const bHi = Contrast.blend(fill, fill.a, grayLinear(Math.max(wp.lo, wp.hi)))
            const own = Math.min(Contrast.ratio(theme.text, bLo), Contrast.ratio(theme.text, bHi))
            const inv = Math.min(Contrast.ratio(theme.base, bLo), Contrast.ratio(theme.base, bHi))
            const expectedInverse = inv > own + 0.05
            const expectedRatio = expectedInverse ? inv : own
            ok(plan.inverse === expectedInverse, "inverse selection", { wp: wp.name, name, plan, own, inv })
            ok(Math.abs(plan.ratio - expectedRatio) < 1e-9, "ratio must use the real fill alpha", { wp: wp.name, name, plan, expectedRatio })
            ok(plan.contour === (plan.ratio < tr.minTextRatio), "contour only where one ink cannot pass", { wp: wp.name, name, plan })
            if (fill.a === 0 && wp.framelessContour) {
                ok(plan.contour === true, "saturated or mixed wallpaper needs a contour when frameless", { wp: wp.name, name, plan })
            } else if (fill.a === 0) {
                ok(plan.contour === false && plan.ratio >= tr.minTextRatio,
                    "calm wallpaper should read without contour when frameless", { wp: wp.name, name, plan })
            }
            for (const [roleName, role] of Object.entries(theme)) {
                const ink = Contrast.widgetInk(role, plan.background)
                const composited = Contrast.blend(ink, ink.a, plan.background)
                const target = roleName === "text" ? tr.minTextRatio : tr.minGraphicRatio
                ok(Contrast.ratio(composited, plan.background) >= target, `role ${roleName} contrast`, {
                    wp: wp.name, name, ratio: Contrast.ratio(composited, plan.background), target
                })
            }
        }
        const frameless = { r: theme.base.r, g: theme.base.g, b: theme.base.b, a: 0 }
        for (const luma of [wp.lo, wp.mean, wp.hi]) {
            const bg = Contrast.widgetBackground(luma, frameless)
            ok(Math.abs(Contrast.luminance(bg) - luma) < 1e-5, "alpha 0 must add no backing", { wp: wp.name, luma, got: Contrast.luminance(bg) })
        }
    }
})

check("WidgetFrame keeps frameless widgets free of plate, veil, border, sheen, backdrop and hover ink", () => {
    const frameSrc = readFileSync(join(root, "modules/widgets/WidgetFrame.qml"), "utf8")
    const contextPath = join(root, "modules/widgets/WidgetVisualContext.qml")
    const contextSrc = existsSync(contextPath) ? readFileSync(contextPath, "utf8") : ""
    const src = frameSrc + "\n" + contextSrc
    ok(src.includes("Contrast.foregroundPlan"), "widget frame/context does not use foregroundPlan")
    ok(!src.includes("RectangularShadow"), "widget frame/context still contains a RectangularShadow veil")
    ok(!src.includes("framelessPlan"), "widget frame/context still references the old framelessPlan veil")
    ok(!/\bveil\b/i.test(src), "widget frame/context still mentions a veil")
    ok(/fillMode:\s*root\.isFrameless\s*\?\s*"none"/.test(frameSrc), "frameless fillMode must be none")
    ok(/borderMode:.*root\.isFrameless\s*\?\s*"none"/.test(frameSrc), "frameless borderMode must be none")
    ok((frameSrc.match(/visible:\s*!root\.isFrameless/g) || []).length >= 2, "glass sheen/backdrop must be hidden when frameless")
    ok(/active:\s*root\.visible\s*&&\s*!root\.isFrameless/.test(frameSrc), "pointer ink must be off when frameless (hover included)")
    ok(/isFrameless\s*\?\s*Qt\.rgba\(0,\s*0,\s*0,\s*0\)\s*:\s*frame\.fillColor/.test(src),
        "frameless foreground plan must receive zero alpha, never the fill")
})

// ---------------------------------------------------------------------------------------------------------------
// 6. Fixture integrity: rotation axes, targeted cases and representative content for the render harness.
// ---------------------------------------------------------------------------------------------------------------
check("rotation and targeted-case fixtures cover every widget type and required axis", () => {
    const types = Object.keys(WM.CATALOG)
    for (const key of ["sizes", "palettes", "wallpapers", "opacityEndpoints", "motions", "reducedMotion",
        "renderers", "displayScales", "details", "typeScales"]) {
        ok(Array.isArray(rot[key]) && rot[key].length > 0, "rotation axis missing " + key)
    }
    ok(rot.sizes.includes("min") && rot.sizes.includes("default") && rot.sizes.includes("max"), "size rotation incomplete")
    ok(rot.opacityEndpoints.includes(0) && rot.opacityEndpoints.includes(1), "opacity endpoints incomplete")
    ok(rot.renderers.includes("hardware") && rot.renderers.includes("software"), "renderer rotation incomplete")
    ok(rot.reducedMotion.includes(true) && rot.reducedMotion.includes(false), "reduced motion rotation incomplete")
    for (const t of types) {
        ok(rot.representativeContent[t] && typeof rot.representativeContent[t] === "object", "representative content missing " + t)
    }
    for (const t of Object.keys(rot.representativeContent)) ok(types.includes(t), "representative content unknown type " + t)
    const ids = new Set()
    for (const c of rot.targetedCases) {
        ok(c.id && !ids.has(c.id), "duplicate targeted case " + c.id)
        ids.add(c.id)
        ok(types.includes(c.widget), "targeted case unknown widget " + c.widget)
    }
    for (const wanted of ["long-labels", "empty-data", "disconnected-device", "duplicate-widgets", "monitor-removal", "profile-change"]) {
        ok(ids.has(wanted), "targeted fixture missing " + wanted)
    }
})

// ---------------------------------------------------------------------------------------------------------------
// 7. Creation and patching must preserve geometry even when a display has been temporarily resized.
check("visual settings survive creation and independent edits without refitting geometry", () => {
    const bounds = {x: 0, y: 0, w: 2000, h: 1200}
    const settings = {visual: "stencil", typeScale: "prominent", motion: "off", detail: "high"}
    const list = WM.addWidget([], "clock", bounds, "saved", {...settings, opacity: 0, fill: "frameless", x: 1200})
    for (const [k,v] of Object.entries(settings)) ok(list[0][k] === v, "lost " + k)
    const changed = WM.updateWidget(list, "saved", {visual:"technical"}, {...bounds, w: 640})
    ok(changed[0].visual === "technical" && list[0].visual === "stencil", "visual edit mutated source")
    for (const key of Object.keys(list[0])) if (key !== "visual")
        ok(list[0][key] === changed[0][key], "unrelated change in " + key)
})

// The Node matrix does not claim coverage from independent render or interaction suites.
notePending("full content-mask pixel comparison",
    "tools/widget-render-check.py --all compares the outer margin against five backgrounds, not every interior pixel")
notePending("GPU rendering and active data sources",
    "the isolated software renderer cannot verify hardware shaders, playback or live services")
notePending("compositor input routing",
    "tools/widget-picker-check.mjs covers draft, hover, keyboard and focus offscreen; Wayland routing still needs compositor testing")

// ---------------------------------------------------------------------------------------------------------------
// Report.
// ---------------------------------------------------------------------------------------------------------------
const comboCount = layouts.length * (WV ? reg.visuals.length : 1) * reg.fills.length * reg.tones.length
for (const f of failed) console.error("FAIL " + f.name + "\n  " + f.error)
if (failed.length) {
    console.error(`widget-visuals-check: ${passed.length} passed, ${failed.length} failed, ${pending.length} pending`)
    process.exit(1)
}
console.log(`widget-visuals-check: ${passed.length} active checks passed`)
if (WV) {
    console.log(`matrix: ${layouts.length} layouts × ${reg.visuals.length} visuals × ${reg.fills.length} fills × ${reg.tones.length} tones = ${comboCount} combinations`)
} else {
    console.log(`matrix: ${layouts.length} layouts × ${reg.fills.length} fills × ${reg.tones.length} tones = ${comboCount} combinations (visual resolver pending)`)
}
if (pending.length) {
    console.log(`pending coverage (${pending.length}):`)
    for (const p of pending) console.log(`  - ${p.name}: ${p.reason}`)
}
if (strict && pending.length) process.exit(1)
