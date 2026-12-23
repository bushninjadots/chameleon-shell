#!/usr/bin/env node
// day-ribbon-check — unit tests for modules/bar/DayRibbonMath.js + DayRibbon integration contracts.
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const src = readFileSync(root + "modules/bar/DayRibbonMath.js", "utf8")
    .replace(/^\.pragma library\s*$/m, "")
    .replace(/^\.import .*$/gm, "")
const M = {}
vm.runInNewContext(
    src + "\n;Object.assign(M, { clamp, pad2, dayKey, dayBounds, formatFrac, collectMarkers, hourTicks, sampleContour, contourFromPath, contourRuns, contourY, mouthMask, nearestMarker })",
    { M, Math, Date, Number, String, Array, Boolean }
)

let fails = 0
const ok = (name, cond, got) => {
    if (!cond) {
        fails++
        console.log("FAIL " + name + (got === undefined ? "" : " got=" + JSON.stringify(got)))
    }
}

// 1. Day bounds (normal day + fraction accuracy)
const noon = new Date(2026, 11, 14, 12, 0, 0, 0)
const db = M.dayBounds(noon)
ok("dayBounds dayKey", db.dayKey === "2026-12-14", db.dayKey)
ok("dayBounds noon frac ~ 0.5", Math.abs(db.frac - 0.5) < 0.001, db.frac)
ok("dayBounds span 24h", db.endMs - db.startMs === 86400000, db.endMs - db.startMs)

// 2. Time formatting (24h & 12h + bounds clamping)
ok("formatFrac 0 24h", M.formatFrac(0, false) === "00:00", M.formatFrac(0, false))
ok("formatFrac 0.5 24h", M.formatFrac(0.5, false) === "12:00", M.formatFrac(0.5, false))
ok("formatFrac 0 12h", M.formatFrac(0, true) === "12:00 AM", M.formatFrac(0, true))
ok("formatFrac 0.5 12h", M.formatFrac(0.5, true) === "12:00 PM", M.formatFrac(0.5, true))
ok("formatFrac clamp >1", M.formatFrac(1.5, false) === "23:59", M.formatFrac(1.5, false))

// 3. Reminder & timer marker collection
const rPast = new Date(2026, 11, 14, 9, 0, 0, 0).getTime()
const rSoon = new Date(2026, 11, 14, 18, 0, 0, 0).getTime()
const rOtherDay = new Date(2026, 11, 15, 10, 0, 0, 0).getTime()
const notes = [
    { id: "1", day: "2026-12-14", text: "Standup", remindAt: rPast, fired: false },
    { id: "2", day: "2026-12-14", text: "Dentist", remindAt: rSoon, fired: false },
    { id: "3", day: "2026-12-14", text: "No reminder", remindAt: 0, fired: false },
    { id: "4", day: "2026-12-15", text: "Tomorrow", remindAt: rOtherDay, fired: false }
]
const timers = [
    { id: "t1", label: "Tea", endsAt: noon.getTime() + 1800000, pausedLeft: null },
    { id: "t2", label: "Paused", endsAt: noon.getTime() + 3600000, pausedLeft: 60000 },
    { id: "t3", label: "Next day", endsAt: db.endMs + 600000, pausedLeft: null }
]
const markers = M.collectMarkers(notes, timers, noon.getTime(), db.startMs, db.endMs, db.dayKey, false)
ok("collectMarkers count === 3", markers.length === 3, markers.length)
ok("collectMarkers sorted ascending", markers[0].frac < markers[1].frac && markers[1].frac < markers[2].frac)
ok("collectMarkers past reminder detected", markers[0].kind === "reminder" && markers[0].past === true && markers[0].clock === "09:00", markers[0])
ok("collectMarkers active timer fromFrac", markers[1].kind === "timer" && Math.abs(markers[1].fromFrac - 0.5) < 0.001 && markers[1].label === "Tea", markers[1])
ok("collectMarkers upcoming reminder", markers[2].kind === "reminder" && markers[2].past === false && markers[2].clock === "18:00", markers[2])

// 4. Hour ticks (full bar vs right island slice)
const fullTicks = M.hourTicks(1904, 0, 1904, 2, 1902, false)
ok("hourTicks skips x<2 and x>w-2 -> 23 interior hours", fullTicks.length === 23, fullTicks.length)
ok("hourTicks noon tier", fullTicks.find(t => t.hour === 12)?.tier === "noon")
ok("hourTicks cardinal 6/18 tier", fullTicks.filter(t => t.tier === "cardinal").map(t => t.hour).join(",") === "6,18")
const sliceTicks = M.hourTicks(1904, 952, 400, 4, 396, true)
ok("hourTicks island slice shifts x by sx", sliceTicks.every(t => t.x >= 4 && t.x <= 396) && sliceTicks[0].label === "1 PM", sliceTicks[0])

// 5. Contour sampling & concave notch interpolation + rounded tip NaN fallback
const mockCtx = {
    isPointInPath(x, y) {
        if (x < 6 || x > 94) return false // rounded ends outside span
        const top = 1
        const inNotch = x >= 40 && x <= 60
        const bot = inNotch ? 38 : 30
        return y >= top && y <= bot
    }
}
const cTab = M.sampleContour(mockCtx, 100, 40, false, 1.5, 2)
ok("contour flat section y ~ 28.5", Math.abs(M.contourY(cTab, 20, -1) - 28.5) < 0.01, M.contourY(cTab, 20, -1))
ok("contour notch bay y ~ 36.5", Math.abs(M.contourY(cTab, 50, -1) - 36.5) < 0.01, M.contourY(cTab, 50, -1))
ok("contour top-bar flip y ~ 2.5", Math.abs(M.contourY(M.sampleContour(mockCtx, 100, 40, true, 1.5, 2), 20, -1) - 2.5) < 0.01)
ok("contour fallback at rounded void uses neighbor/fallback", isFinite(M.contourY(cTab, 1, -1)))

// 6. Mouth mask & nearest marker hit testing
const cut = { x1: 200, x2: 300 }
ok("mouthMask outside === 1", M.mouthMask(150, cut, 10) === 1 && M.mouthMask(350, cut, 10) === 1)
ok("mouthMask inside === 0", M.mouthMask(250, cut, 10) === 0 && M.mouthMask(200, cut, 10) === 0)
ok("mouthMask midpoint ramp === 0.5", Math.abs(M.mouthMask(195, cut, 10) - 0.5) < 0.001, M.mouthMask(195, cut, 10))
ok("nearestMarker hits within 9px", M.nearestMarker(markers, 1904, 0, 0.75 * 1904 + 4, 9)?.label === "Dentist")
ok("nearestMarker misses outside radius", M.nearestMarker(markers, 1904, 0, 100, 9) === null)

// the contour worked out from the path matches the one sampled point by point
{
    const W = 200, H = 40, path = "M 0 10 L 60 10 L 80 26 L 120 26 L 140 10 L 200 10 L 200 0 L 0 0 Z"
    const floor = x => x <= 60 || x >= 140 ? 10 : x < 80 ? 10 + (x - 60) * 0.8 : x <= 120 ? 26 : 26 - (x - 120) * 0.8
    const ctx = { isPointInPath: (x, y) => y >= 0 && y <= floor(x) }
    for (const top of [false, true]) {
        const a = M.sampleContour(ctx, W, H, top, 1.5, 2), b = M.contourFromPath(path, W, H, top, 1.5, 2)
        const worst = b && a.ys.length === b.ys.length ? Math.max(...a.ys.map((y, i) => isNaN(y) && isNaN(b.ys[i]) ? 0 : isNaN(y) || isNaN(b.ys[i]) ? 99 : Math.abs(y - b.ys[i]))) : 99
        ok("contourFromPath matches the sampled contour, fromTop " + top + " (" + worst + ")", worst <= 1)
    }
    ok("contourFromPath gives up on a path it cannot read", M.contourFromPath("M 0 0 A 5 5 0 0 1 9 9", W, H, false, 1.5, 2) === null)
    const flat = { step: 2, width: 20, ys: [5, 5, 5, 5, NaN, 5, 5, 5] }
    const runs = M.contourRuns(flat, 100, () => 1)
    ok("contourRuns: one line per level stretch, broken at gaps", runs.length === 2 && runs[0].pts.length === 4 && runs[1].pts.length === 4)
    ok("contourRuns: nothing where hidden", M.contourRuns(flat, 100, () => 0).length === 0)
}

if (fails > 0) process.exit(1)
console.log("day-ribbon-check: all cases pass")
