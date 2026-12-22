#!/usr/bin/env node
// wall-zones-check — tests Contrast zone helpers, tools/wall-zones.py caching & fallback, and QML hygiene.
import assert from "node:assert/strict"
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { hasProgram, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
let pass = 0
function ok(name, cond, detail) { assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : "")); pass++ }

const C = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/theme/Contrast.js"), "utf8"))
    + "\n;Object.assign(C, { zoneScrimAlpha, zoneGlassFloor })",
    { C, Math, Number, Infinity }
)
ok("zoneScrimAlpha auto dark luma = 0", C.zoneScrimAlpha("auto", 0.15) === 0)
ok("zoneScrimAlpha auto bright luma > 0.5", C.zoneScrimAlpha("auto", 0.90) > 0.5 && C.zoneScrimAlpha("auto", 0.90) <= 0.68)
ok("zoneScrimAlpha scrim = 0.70, light = 0", C.zoneScrimAlpha("scrim", 0.1) === 0.70 && C.zoneScrimAlpha("light", 0.9) === 0)
ok("zoneGlassFloor clamps <= 0.85", C.zoneGlassFloor("auto", 1.0) <= 0.85 && C.zoneGlassFloor("auto", 0.1) === 0)

const hasMagick = hasProgram("magick")   // wall-zones.py reads pixels with ImageMagick 7
const dir = mkdtempSync(join(tmpdir(), "wall-zones-"))
try {
    const cache = join(dir, "cache.json")
    const missing = spawnSync("python3", [join(root, "tools/wall-zones.py"), join(dir, "missing.png"), "--cache", cache], { encoding: "utf8" })
    const mj = JSON.parse(missing.stdout)
    ok("wall-zones.py degrades gracefully for missing image", missing.status === 0 && mj.ok && mj.zones.top === 0.15)

    if (hasMagick) {
        // a 3:2 PPM: white top quarter, black below
        const ppm = join(dir, "split.ppm")
        let px = ""
        // 96x64 (larger than the 48-cell grid: real wallpapers are always scaled down)
        for (let y = 0; y < 64; y++) for (let x = 0; x < 96; x++) px += y < 16 ? "255 255 255 " : "0 0 0 "
        writeFileSync(ppm, "P3\n96 64\n255\n" + px + "\n")

        // a 3:2 screen sees the whole 3:2 image (no crop)
        const r1 = spawnSync("python3", [join(root, "tools/wall-zones.py"), ppm, "--screen", "1200x800", "--cache", cache], { encoding: "utf8" })
        const j1 = JSON.parse(r1.stdout)
        ok("wall-zones.py measures bright top vs dark bottom", r1.status === 0 && j1.zones.top > 0.9 && j1.zones.bottom < 0.05, j1.zones)
        ok("wall-zones.py grid: 48 cells wide at the screen's aspect, white top row, black bottom row",
            j1.grid && j1.grid.w === 48 && j1.grid.h === 32 && j1.grid.cells.length === 48 * 32
            && j1.grid.cells[0] > 0.9 && j1.grid.cells[48 * 31] < 0.05, j1.grid && [j1.grid.w, j1.grid.h])

        // a 16:9 screen crops the 3:2 image top and bottom (fill, centred), like the wallpaper daemon: less of the white band
        const r16 = spawnSync("python3", [join(root, "tools/wall-zones.py"), ppm, "--screen", "1920x1080", "--cache", cache], { encoding: "utf8" })
        const j16 = JSON.parse(r16.stdout)
        const whiteRows = g => { let n = 0; for (let y = 0; y < g.h; y++) if (g.cells[y * g.w] > 0.5) n++; return n / g.h }
        ok("wall-zones.py crops to the screen's aspect", j16.grid && j16.grid.h === 27 && whiteRows(j16.grid) < whiteRows(j1.grid) && j16.cached === false,
            j16.grid && [whiteRows(j16.grid), whiteRows(j1.grid)])

        const r2 = spawnSync("python3", [join(root, "tools/wall-zones.py"), ppm, "--screen", "1200x800", "--cache", cache], { encoding: "utf8" })
        const j2 = JSON.parse(r2.stdout)
        ok("wall-zones.py hits cache on second run", r2.status === 0 && j2.cached === true && j2.zones.top === j1.zones.top)
    }
} finally {
    rmSync(dir, { recursive: true, force: true })
}

const pond = readFileSync(join(root, "modules/wallpaper/ProceduralWallpaper.qml"), "utf8")
ok("koi actions have named accessible buttons", ["Accessible.role: Accessible.Button", "Accessible.name:", "Accessible.onPressAction:", "wall.paw(wall.width", "wall.feed(wall.width"].every(s => pond.includes(s)))

const lineCount = s => s ? s.split("\n").length - Number(s.endsWith("\n")) : 0
ok("count physical lines", lineCount("") === 0 && lineCount("x\n") === 1 && lineCount("x") === 1 && lineCount("x\n\n") === 2)

for (const [rel, max] of [["services/WallZonesService.qml", 350], ["services/Theme.qml", 350], ["components/AdaptiveContainer.qml", 250]]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} <= ${max} lines`, lineCount(src) <= max, lineCount(src))
}

if (!hasMagick) skip("measuring an image: needs ImageMagick 7 (magick), which is not installed; the other cases passed")
console.log(`wall-zones-check: ${pass}/${pass} checks passed`)
