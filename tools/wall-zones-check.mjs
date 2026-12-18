#!/usr/bin/env node
// wall-zones-check — tests Contrast zone helpers, tools/wall-zones.py caching & fallback, and QML hygiene.
import assert from "node:assert/strict"
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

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

const dir = mkdtempSync(join(tmpdir(), "wall-zones-"))
try {
    const cache = join(dir, "cache.json")
    const missing = spawnSync("python3", [join(root, "tools/wall-zones.py"), join(dir, "missing.png"), "--cache", cache], { encoding: "utf8" })
    const mj = JSON.parse(missing.stdout)
    ok("wall-zones.py degrades gracefully for missing image", missing.status === 0 && mj.ok && mj.zones.top === 0.15)

    // Create a 12x8 PPM (white top 2 rows, black bottom 6 rows) if magick is available
    const ppm = join(dir, "split.ppm")
    let px = ""
    for (let y = 0; y < 8; y++) for (let x = 0; x < 12; x++) px += y < 2 ? "255 255 255 " : "0 0 0 "
    writeFileSync(ppm, "P3\n12 8\n255\n" + px + "\n")

    const r1 = spawnSync("python3", [join(root, "tools/wall-zones.py"), ppm, "--cache", cache], { encoding: "utf8" })
    const j1 = JSON.parse(r1.stdout)
    ok("wall-zones.py measures bright top vs dark bottom", r1.status === 0 && j1.zones.top > 0.9 && j1.zones.bottom < 0.05)

    const r2 = spawnSync("python3", [join(root, "tools/wall-zones.py"), ppm, "--cache", cache], { encoding: "utf8" })
    const j2 = JSON.parse(r2.stdout)
    ok("wall-zones.py hits cache on second run", r2.status === 0 && j2.cached === true && j2.zones.top === j1.zones.top)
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

console.log(`wall-zones-check: ${pass}/${pass} checks passed`)
