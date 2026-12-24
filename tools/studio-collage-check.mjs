#!/usr/bin/env node
// studio-collage-check — the Studio's collage: the preview's arithmetic, and what tools/make-panels.sh draws for every
// layout. Run: node tools/studio-collage-check.mjs (exit 1 on any failure, 77 without ImageMagick)
import { spawnSync } from "node:child_process"
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const C = {}
vm.runInNewContext(readFileSync(new URL("../modules/wallpaper/Collage.js", import.meta.url), "utf8").replace(/^\.pragma library\s*/m, "")
    + "\n;Object.assign(C, { inside, panelAt, shift, spread, drawings })", { C, Math, Object })
let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const near = (a, b, by = 1e-6) => Math.abs(a - b) < by

const square = [[0, 0], [0.5, 0], [0.5, 1], [0, 1]], slanted = [[0.2, 0], [0.4, 0], [0.3, 1], [0.1, 1]]
check("a point is found in its panel", C.inside(square, 0.25, 0.5) && !C.inside(square, 0.6, 0.5) && C.inside(slanted, 0.35, 0.1) && !C.inside(slanted, 0.35, 0.9))
check("the topmost panel answers", C.panelAt([{ points: square }, { points: slanted }], 0.25, 0.5) === 1 && C.panelAt([{ points: square }], 0.9, 0.5) === -1)
const panel = { points: square, x: 0.5, y: 0.5, zoom: 1, across: 1, down: 1 }
check("a drag moves the picture with the hand", near(C.spread(C.shift(panel, 0.1, 0, 1)).x - C.spread(panel).x, 0.1))
check("it stops where the panel would stay empty", near(C.shift(panel, 5, 5, 1).x, 0.25) && near(C.shift(panel, -5, 5, 1).x, 0.75) && C.shift(panel, 0, 5, 1).y === 0.5)
check("zoom stays between 1 and 6", C.shift(panel, 0, 0, 0.1).zoom === 1 && C.shift(panel, 0, 0, 99).zoom === 6 && near(C.shift(panel, 0, 0, 2).across, 2))

const tool = fileURLToPath(new URL("make-panels.sh", import.meta.url))
if (spawnSync("magick", ["-version"]).error) { console.log(fails ? "failed" : "SKIP the drawing needs ImageMagick (magick)"); process.exit(fails ? 1 : 77) }
const dir = mkdtempSync(join(tmpdir(), "collage-"))
process.on("exit", () => rmSync(dir, { recursive: true, force: true }))
const env = { ...process.env, XDG_CACHE_HOME: join(dir, "cache"), XDG_DATA_HOME: join(dir, "data") }
const magick = (...args) => { const r = spawnSync("magick", args, { encoding: "utf8" }); if (r.status) throw new Error(r.stderr); return r.stdout.trim() }
const make = (mode, out, pictures, ...more) => {
    const r = spawnSync(tool, [mode, join(dir, out), ...pictures.map(p => join(dir, p)), ...more], { encoding: "utf8", env })
    return { code: r.status, err: r.stderr.trim(), told: r.stdout.startsWith("{") ? JSON.parse(r.stdout) : null }
}
const at = (file, x, y) => magick(join(dir, file), "-format", `%[fx:int(255*p{${x},${y}}.r+.5)],%[fx:int(255*p{${x},${y}}.g+.5)],%[fx:int(255*p{${x},${y}}.b+.5)]`, "info:").split(",").map(Number)
const is = (pixel, want) => pixel.every((v, i) => Math.abs(v - want[i]) < 30)

const inks = [[255, 0, 0], [0, 255, 0], [0, 0, 255], [255, 255, 0], [255, 0, 255], [0, 255, 255]], sizes = ["300x200", "200x300", "240x240", "400x200", "160x300", "300x240"]
const six = inks.map((c, i) => { const name = i === 2 ? "c é #%.png" : `p${i}.png`; magick("-size", sizes[i], `xc:rgb(${c.join()})`, join(dir, name)); return name })
const modes = Object.keys(C.drawings)
check("every layout has a drawing", modes.length === 11 && modes.every(m => C.drawings[m].parts.length > 1))
const middle = pts => { const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]); return [(Math.min(...xs) + Math.max(...xs)) / 2, (Math.min(...ys) + Math.max(...ys)) / 2] }
for (const mode of modes) for (const [n, w, h] of [[2, 480, 270], [6, 480, 270], [5, 270, 480]]) {
    const r = make(mode, "o.png", six.slice(0, n), "--size", `${w}x${h}`, "--json", "--draft")
    const panels = r.told?.panels ?? []
    const whole = panels.length === n && panels.every(p => p.points.length > 2 && p.points.flat().every(v => v > -1e-6 && v < 1 + 1e-6))
    const seen = panels.filter(p => p.image !== r.told.backdrop).every(p => { const [x, y] = middle(p.points); return is(at("o.png", Math.round(x * w), Math.round(y * h)), inks[p.image]) })
    check(`${mode}, ${n} pictures at ${w} × ${h}: every picture is in its own place`, r.code === 0 && whole && seen && magick("identify", "-format", "%wx%h", join(dir, "o.png")) === `${w}x${h}`, r)
}
{   // the subject and the hand decide what shows
    magick("-size", "900x200", "xc:gray20", "-fill", "red", "-draw", "rectangle 700,20 800,180", join(dir, "wide.png"))
    const own = make("strips", "s.png", ["wide.png", "p1.png"], "--size", "400x400", "--json"), hand = make("strips", "s.png", ["wide.png", "p1.png"], "--size", "400x400", "--json", "--place", "1:0.1,0.5,1")
    check("the part with the subject is chosen", own.told.panels[0].x > 0.7, own.told?.panels[0])
    check("a place given by hand wins, and stays inside the picture", hand.told.panels[0].x < 0.2 && hand.told.panels[0].x >= 0.5 * 200 / 900 / 2 && is(at("s.png", 100, 200), [51, 51, 51]), hand.told?.panels[0])
}
{   // photos stored on their side, spacing, ground
    magick("-size", "300x200", "gradient:red-blue", "-strip", join(dir, "side.jpg"))
    const exif = Buffer.from("ffe10022457869660000" + "49492a0008000000" + "0100" + "120103000100000006000000" + "00000000", "hex"), plain = readFileSync(join(dir, "side.jpg"))
    writeFileSync(join(dir, "side.jpg"), Buffer.concat([plain.subarray(0, 2), exif, plain.subarray(2)]))
    const r = make("mosaic", "m.png", ["side.jpg", "p0.png"], "--size", "400x200", "--json")
    check("a photo stored on its side counts upright", r.told.panels[0].across * 400 < r.told.panels[0].down * 200, r.told?.panels)
    const wide = size => { const p = make("strips", "g.png", ["p0.png", "p1.png"], "--size", size, "--gap", "24", "--json").told.panels; return p[1].points[0][0] - p[0].points[1][0] }
    check("the space between is the same share in the preview", near(wide("480x270"), wide("1920x1080"), 1e-3))
    make("strips", "g.png", ["p0.png", "p1.png"], "--size", "401x200", "--gap", "0", "--bg", "#ffffff")
    check("no space leaves no seam", [199, 200, 201, 202].every(x => { const [r2, g, b] = at("g.png", x, 100); return b < 40 && r2 + g > 200 }), [199, 200, 201, 202].map(x => at("g.png", x, 100)))
    make("slice", "l.png", ["p0.png", "p1.png"], "--size", "480x270", "--bg", "light")
    check("the ground can be chosen", is(at("l.png", 2, 2), [238, 233, 223]), at("l.png", 2, 2))
}
{   // what goes wrong is said
    const gone = make("strips", "x.png", ["p0.png", "nope.png"])
    writeFileSync(join(dir, "bad.jpg"), "not a picture")
    const bad = make("strips", "x.png", ["p0.png", "bad.jpg"])
    check("a missing or broken picture is named", gone.code === 1 && gone.err === "nope.png is not there any more." && bad.code === 1 && bad.err === "bad.jpg cannot be read.", [gone, bad])
    check("wrong orders are refused", make("strips", "x.png", ["p0.png"]).code === 2 && make("nope", "x.png", ["p0.png", "p1.png"]).code === 2 && make("strips", "x.png", ["p0.png", "p1.png"], "--gap", "wide").code === 2)
    check("nothing half-made stays behind", !existsSync(join(dir, "x.png")) && !readdirSync(dir).some(f => f.startsWith(".")))
}
console.log(fails ? `${fails} failed` : "all passed")
process.exit(fails ? 1 : 0)
