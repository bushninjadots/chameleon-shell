#!/usr/bin/env node
// sleeper-figure-check — tools/sleeper-figure.py makes, wears and removes figures, in a data folder of its own.
// Run: node tools/sleeper-figure-check.mjs   (exit 1 on any failure, 77 without ImageMagick)
import { execFileSync, spawnSync } from "node:child_process"
import { existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from "node:fs"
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
    r = run("remove", id)
    check("removed, and nothing of it stays", r.j?.ok && r.j.figures.length === 0 && readdirSync(join(dir, "figures")).filter(f => f.startsWith(id)).length === 0, r)
    check("then no figure is worn", !existsSync(join(dir, "sleeper-figure.png.ok")), r.j?.worn)
    check("the picture itself is untouched", existsSync(ball))
} finally { rmSync(home, { recursive: true, force: true }) }

console.log(fails ? "\n" + fails + " failed" : "\nall passed")
process.exit(fails ? 1 : 0)
