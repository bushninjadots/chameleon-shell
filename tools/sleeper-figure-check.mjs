#!/usr/bin/env node
// sleeper-figure-check — tools/sleeper-figure.py makes, wears and removes figures, in a data folder of its own.
// Run: node tools/sleeper-figure-check.mjs   (exit 1 on any failure, 77 without ImageMagick)
import { execFileSync, spawnSync } from "node:child_process"
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, unlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

if (spawnSync("magick", ["-version"]).status !== 0) { console.log("SKIP ImageMagick (magick) is not installed"); process.exit(77) }
const home = mkdtempSync(join(tmpdir(), "chameleon-figure-")), dir = join(home, "chameleon")
const tool = fileURLToPath(new URL("sleeper-figure.py", import.meta.url))
const run = (...args) => { const r = spawnSync(tool, args, { env: { ...process.env, XDG_DATA_HOME: home }, encoding: "utf8" }); let j = null; try { j = JSON.parse(r.stdout) } catch {} return { code: r.status, j, err: r.stderr } }
const worn = () => JSON.parse(readFileSync(join(dir, "sleeper-figure.png.ok"), "utf8"))
let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }

try {
    const ball = join(home, "my ball é.png")
    execFileSync("magick", ["-size", "300x300", "xc:white", "-fill", "gray40", "-draw", "circle 150,150 150,50", "-fill", "gray80", "-draw", "circle 120,110 120,80", ball])
    let r = run("list")
    check("nothing there yet", r.code === 0 && r.j?.ok && r.j.figures.length === 0, r)
    r = run("make", ball)
    let id = r.j?.made
    check("a picture becomes a figure and is worn", r.code === 0 && r.j?.ok && !!id && r.j.worn === id && r.j.figures.length === 1 && worn().id === id, r)
    check("a plain background is taken away", r.j?.how === "plain", r.j?.how)
    const png = readFileSync(join(dir, "figures", id + ".png"))
    check("it is what the shader reads: 1024 wide, 8 bits, RGB", png.readUInt32BE(16) === 1024 && png[24] === 8 && png[25] === 2, png.subarray(0, 26).toString("hex"))
    check("only its owner can read it", (statSync(join(dir, "figures", id + ".png")).mode & 0o077) === 0)
    // the grains, as the shader reads them: where they sit and how bright they are
    const grains = i => {
        const raw = execFileSync("magick", [join(dir, "figures", i + ".png"), "-depth", "8", "rgb:-"], { maxBuffer: 1 << 26 }), out = []
        for (let q = 9 * 16000; q < raw.length / 6; q++) { const o = q * 6; out.push([(raw[o] * 16 + (raw[o + 2] >> 4)) / 4095, (raw[o + 1] * 16 + (raw[o + 2] & 15)) / 4095, (raw[o + 3] - 2) / 83]) }
        return out
    }
    {   // spread evenly: a block by itself covers the ball without holes (8 to 10 in a hundred cells are thin, most at the rim; chance alone leaves 13 to 15)
        const cells = new Map(); let n = 0
        for (const [x, y] of grains(id).slice(0, 16000)) { const dx = (x - 0.5) * 1200 / 720, dy = y - 0.525; if (Math.hypot(dx, dy) > 0.40) continue; n++; const k = Math.floor(x * 80) + "," + Math.floor(y * 48); cells.set(k, (cells.get(k) || 0) + 1) }
        const counts = [...cells.values()].sort((a, b) => a - b), middle = counts[counts.length >> 1]
        check("the grains lie evenly", n > 8000 && counts[Math.floor(counts.length * 0.11)] > middle * 0.55, [n, middle, counts[Math.floor(counts.length * 0.11)]])
    }
    r = run("eyes", id, "0.4", "0.5", "0.6", "0.5")
    check("its eyes are kept", r.j?.ok && worn().eyes.length === 2, r)
    check("eyes outside the figure are refused", run("eyes", id, "0.4", "0.5", "6", "0.5").j?.ok === false && worn().eyes[1][0] === 0.6)
    check("no eyes again", run("eyes", id).j?.ok && worn().eyes.length === 0)
    const text = join(home, "notes.png"); writeFileSync(text, "not a picture")
    for (const [name, args] of [["a file that is no picture", ["make", text]], ["a missing file", ["make", join(home, "none.png")]], ["a path as a name", ["eyes", "../../x"]], ["removing by path", ["remove", "../sleeper-figure"]]]) {
        r = run(...args)
        check(name + " is refused with a plain message", r.j?.ok === false && typeof r.j.error === "string" && !/Traceback/.test(r.err), r)
    }
    const second = join(home, "second.png")
    execFileSync("magick", [ball, "-negate", second])
    r = run("make", second)
    check("a new picture replaces the one before", r.j?.ok && r.j.figures.length === 1 && r.j.worn === r.j.made && r.j.made !== id && !readdirSync(join(dir, "figures")).some(f => f.startsWith(id)), r)
    id = r.j?.made
    check("it says how it was made", r.j?.figures[0]?.look === "natural" && r.j.figures[0].cut === "auto" && r.j.figures[0].again === true && r.j.helper === false, r)
    run("eyes", id, "0.4", "0.5", "0.6", "0.5")
    r = run("again", id, "--look", "outline"); id = r.j?.made
    check("made again another way, eyes and name kept", r.j?.ok && r.j.figures.length === 1 && r.j.figures[0].look === "outline" && r.j.figures[0].name === "second" && worn().eyes.length === 2, r)
    check("a look there is not is refused", run("again", id, "--look", "loud").j?.ok === false && worn().id === id)
    r = run("again", id, "--cut", "whole"); id = r.j?.made
    check("the whole picture on request; the look stays, the eyes go", r.j?.how === "whole" && r.j.figures[0].look === "outline" && worn().eyes.length === 0, r)
    // a sky that runs from dark to light is still a background; a soft blur with no outline anywhere is not a subject
    const sky = join(home, "sky.png"), fog = join(home, "fog.png")
    execFileSync("magick", ["-size", "300x300", "gradient:#102040-#7090c0", "-fill", "#e0b040", "-draw", "rectangle 110,90 190,299", sky])
    r = run("make", sky); id = r.j?.made
    const xs = r.j?.ok ? grains(id).map(g => g[0]) : [0]
    check("a sky that runs from dark to light is taken away", r.j?.how === "plain" && Math.min(...xs.slice(0, 16000)) > 0.3 && Math.max(...xs.slice(0, 16000)) < 0.7, [r, Math.min(...xs.slice(0, 16000))])
    execFileSync("magick", ["-size", "300x300", "radial-gradient:#a0a0a0-#303030", fog])
    r = run("make", fog); id = r.j?.made
    check("a soft picture without an outline is used whole", r.j?.how === "whole", r)
    const coat = join(home, "coat.png")
    execFileSync("magick", ["-size", "300x300", "xc:#d0d0d0", "-fill", "#141414", "-draw", "roundrectangle 80,40 220,299 30,30", "-fill", "#262626", "-draw", "rectangle 120,120 180,240", coat])
    r = run("make", coat); id = r.j?.made
    const dim = grains(id).slice(0, 16000), mean = dim.reduce((t, g) => t + g[2], 0) / dim.length
    check("a dark subject can still be seen", r.j?.ok && mean > 0.25, mean)
    unlinkSync(coat); r = run("again", id)
    check("made again without its picture: a plain message, and the figure stays", r.j?.ok === false && /not there/.test(r.j.error) && worn().id === id, r)
    r = run("remove", id)
    check("removed, and nothing of it stays", r.j?.ok && r.j.figures.length === 0 && readdirSync(join(dir, "figures")).filter(f => f.startsWith(id)).length === 0, r)
    check("then no figure is worn", !existsSync(join(dir, "sleeper-figure.png.ok")), r.j?.worn)
    check("the picture itself is untouched", existsSync(ball))
} finally { rmSync(home, { recursive: true, force: true }) }

console.log(fails ? "\n" + fails + " failed" : "\nall passed")
process.exit(fails ? 1 : 0)
