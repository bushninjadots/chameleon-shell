#!/usr/bin/env node
// studio-viewer-check — the Studio's image viewer: its arithmetic, sorting, the folder scan's turned photos and picked
// files, and what the upscale and trash tools leave behind. Run: node tools/studio-viewer-check.mjs (exit 1 on any failure)
import { spawnSync } from "node:child_process"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const load = (file, names) => { const out = {}; vm.runInNewContext(readFileSync(new URL(file, import.meta.url), "utf8").replace(/^\.pragma library\s*/m, "") + `\n;Object.assign(out, { ${names} })`, { out, Math, Number, String, Infinity }); return out }
const V = load("../modules/wallpaper/StudioViewer.js", "fitScale, clampScale, clampPan, panForZoom, wheelFactor, sizeText, pluginFor, moveCrop, shapeCrop, pullCrop, details")
const S = load("../services/wallpaper/StudioJob.js", "naturalCompare, finish")
const tool = name => fileURLToPath(new URL(name, import.meta.url))
let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const near = (a, b) => Math.abs(a - b) < 1e-9

check("a large picture is shown whole", near(V.fitScale(6000, 4000, false, 1920, 1080, 1), 0.27))
check("turned, it is fitted by its other side", near(V.fitScale(6000, 4000, true, 1920, 1080, 1), 0.18))
check("a small one grows to twice its size at most", V.fitScale(64, 64, false, 1920, 1080, 1) === 2 && V.fitScale(64, 64, false, 1920, 1080, 2) === 1)
check("a drawing grows to the screen", V.fitScale(48, 48, false, 1920, 1080, 1, true) === 22.5)
check("no size yet is no crash", V.fitScale(0, 0, false, 1920, 1080, 1) === 1)
check("zoom stays in range", V.clampScale(99, 0.3) === 16 && V.clampScale(0.001, 0.3) === 0.05 && V.clampScale(0.001, 0.02) === 0.02)
check("a small picture stays centred, a large one leaves no gap", V.clampPan(80, 500, 1000) === 0 && V.clampPan(900, 1600, 1000) === 300 && V.clampPan(-900, 1600, 1000) === -300)
{   // the image point under the pointer must be the same before and after
    const at = 240, pan = 35, from = 0.4, to = 1.3, next = V.panForZoom(pan, at, from, to)
    check("zoom keeps the spot under the pointer", near((at - pan) / from, (at - next) / to), next)
}
check("the wheel goes both ways", V.wheelFactor(120, 0) > 1 && near(V.wheelFactor(120, 0) * V.wheelFactor(-120, 0), 1) && V.wheelFactor(0, 10) > 1)
check("sizes read as people write them", V.sizeText(900) === "1 KB" && V.sizeText(3 * 1024 * 1024) === "3.0 MB" && V.sizeText(0) === "")
check("a missing format names its package", V.pluginFor("a.HEIC") === "kimageformats" && V.pluginFor("a.webp") === "qt6-imageformats" && V.pluginFor("a.jpg") === "")
check("names sort as people count", ["wall 10", "Wall 2", "a", "wall 1"].sort(S.naturalCompare).join() === "a,wall 1,Wall 2,wall 10")
check("a failed job says why", S.finish("upscale", "/o.png", ["t"], 1, false, "no GPU").statusLine === "no GPU" && S.finish("upscale", "/o.png", ["t"], 0, false, "chatter").statusLine === "")

const close = (a, b) => a.length === b.length && a.every((v, i) => Math.abs(v - b[i]) < 1e-6)
const inside = a => a[0] > -1e-9 && a[1] > -1e-9 && a[0] + a[2] < 1 + 1e-9 && a[1] + a[3] < 1 + 1e-9
check("a crop stops at the edges when moved", close(V.moveCrop([0.1, 0.1, 0.5, 0.5], 9, -9), [0.5, 0, 0.5, 0.5]))
check("a corner pulls freely, the opposite one stays", close(V.pullCrop([0.1, 0.1, 0.8, 0.8], 0, 0, 0.3, 0.4, 0), [0.3, 0.4, 0.6, 0.5]))
check("a corner pulled past the other keeps a sliver", V.pullCrop([0.1, 0.1, 0.8, 0.8], 1, 1, -5, -5, 0)[2] > 0)
for (const ratio of [0.2, 1, 3]) for (const [r, b] of [[0, 0], [1, 0], [0, 1], [1, 1]]) {
    const s = V.shapeCrop([0.6, 0.1, 0.4, 0.8], ratio), p = V.pullCrop(s, r, b, r ? 5 : -5, 0.5, ratio)
    check(`a shape of ${ratio} holds and stays inside, corner ${r}${b}`, inside(s) && inside(p) && near(s[2] / s[3], ratio) && near(p[2] / p[3], ratio), [s, p])
}
{
    const rows = V.details("/a/b.jpg", { size: 2048 }, 6000, 4000, { make: "Canon", camera: "Canon R5", exposure: "1/250", aperture: "28/10", iso: "100", focal: "50/1", taken: "2024:05:06 07:08:09" })
    const of = l => rows.find(r => r.label === l)?.value
    check("details read as people write them", of("Camera") === "Canon R5" && of("Exposure") === "1/250 s  ·  f/2.8  ·  ISO 100  ·  50 mm" && of("Taken") === "2024-05-06 07:08:09" && of("Size").includes("24.0 megapixels") && !of("Lens"), rows)
    check("a picture without them has no empty rows", V.details("/b.png", null, 0, 0, {}).map(r => r.label).join() === "Name,Folder")
}

const dir = mkdtempSync(join(tmpdir(), "chameleon-viewer-"))
try {
    // a 300x200 JPEG header, with and without the note "stored on its side"
    const sof = Buffer.from([0xff, 0xc0, 0, 11, 8, 0, 200, 1, 44, 1, 1, 0x11, 0])
    const exif = o => { const b = Buffer.alloc(32); b.write("Exif\0\0II*\0", "latin1"); b.writeUInt32LE(8, 10); b.writeUInt16LE(1, 14); b.writeUInt16LE(0x112, 16); b.writeUInt16LE(3, 18); b.writeUInt32LE(1, 20); b.writeUInt16LE(o, 24); return Buffer.concat([Buffer.from([0xff, 0xe1, 0, 34]), b]) }
    const jpeg = (...parts) => Buffer.concat([Buffer.from([0xff, 0xd8]), ...parts, sof, Buffer.from([0xff, 0xd9])])
    mkdirSync(join(dir, "pics", "inner"), { recursive: true }); mkdirSync(join(dir, "pics", ".hidden"))
    const at = n => join(dir, "pics", n)
    writeFileSync(at("flat.jpg"), jpeg()); writeFileSync(at("side.jpg"), jpeg(exif(6))); writeFileSync(at("up.jpg"), jpeg(exif(1)))
    writeFileSync(at("noext"), jpeg()); writeFileSync(at("other"), jpeg()); writeFileSync(at("bad.jpg"), "no")
    const env = { ...process.env, HOME: dir, XDG_CACHE_HOME: join(dir, "cache") }
    const scan = pick => { const r = spawnSync("python3", [tool("wall-prep-scan.py"), "--stream", "--pick", pick, join(dir, "pics"), "100", "100"], { env, encoding: "utf8" }); return r.stdout.trim().split("\n").map(l => JSON.parse(l)) }
    for (const run of ["first", "cached"]) {
        const last = scan(at("noext")).pop(), of = n => last.files.find(f => f.name === n)
        check(run + " scan: a photo on its side is measured as it is shown", of("side.jpg").w === 200 && of("side.jpg").h === 300 && of("up.jpg").w === 300 && of("flat.jpg").w === 300, last.files)
        check(run + " scan: only the picked file is listed without an extension", of("noext")?.w === 300 && !of("other"))
        check(run + " scan: subfolders are named, hidden ones not", last.dirs.join() === "inner")
        check(run + " scan: size and date come along", of("flat.jpg").size > 0 && of("flat.jpg").mtime > 1e12)
    }
    check("no picked file is fine", scan("").pop().files.length === 4)

    // a stand-in upscaler: writes its output, then succeeds, fails or hangs
    const bin = join(dir, "bin"); mkdirSync(bin)
    const fake = join(bin, "realesrgan-ncnn-vulkan"); writeFileSync(fake, '#!/bin/sh\necho "$@" > "$LOG"\necho part > "$4"\n[ "$MODE" = hang ] && exec sleep 20\n[ "$MODE" = ok ]\n'); chmodSync(fake, 0o755)
    const log = join(dir, "log")
    const up = (mode, out, model, scale, timeout) => spawnSync("timeout", [String(timeout || 20), tool("upscale-wallpaper.sh"), at("flat.jpg"), out, model, scale], { env: { ...env, PATH: bin + ":" + process.env.PATH, MODE: mode, LOG: log }, encoding: "utf8" })
    const out = join(dir, "out.png")
    check("a finished upscale stays", up("ok", out, "realesrgan-x4plus", "2").status === 0 && existsSync(out))
    check("a 4x model is never asked for 2x", /-s 4\b/.test(readFileSync(log, "utf8")))
    up("ok", out, "realesr-animevideov3", "2")
    check("the model that has 2x gets it", /-s 2\b/.test(readFileSync(log, "utf8")))
    check("a file that was there before is kept when it fails", up("fail", out, "realesrgan-x4plus", "4").status === 1 && existsSync(out))
    const half = join(dir, "half.png")
    check("a failed upscale leaves no half picture", up("fail", half, "realesrgan-x4plus", "4").status === 1 && !existsSync(half))
    const t0 = Date.now(); up("hang", half, "realesrgan-x4plus", "4", 1)
    check("stopping it ends the upscaler and leaves nothing", !existsSync(half) && Date.now() - t0 < 8000)

    const gio = join(bin, "gio"); writeFileSync(gio, '#!/bin/sh\necho "$@" > "$LOG"\nexit "${RC:-0}"\n'); chmodSync(gio, 0o755)
    const trash = (file, rc) => spawnSync(tool("trash-image.sh"), [file], { env: { ...env, PATH: bin + ":" + process.env.PATH, LOG: log, RC: rc }, encoding: "utf8" })
    check("trash goes through the desktop's trash", trash(at("flat.jpg"), "0").status === 0 && readFileSync(log, "utf8").startsWith("trash -- "))
    check("a refused trash says so and deletes nothing", trash(at("flat.jpg"), "1").stderr.includes("Could not move") && existsSync(at("flat.jpg")))

    // turning, mirroring, cropping: real pictures, so only where ImageMagick is installed
    if (spawnSync("magick", ["-version"]).status === 0) {
        const run = (...a) => spawnSync("magick", a, { env, encoding: "utf8" }), edit = (...a) => spawnSync(tool("image-edit.sh"), a, { env, encoding: "utf8" })
        const src = join(dir, "four.png"), px = (f, x, y) => run(f, "-format", `%[hex:p{${x},${y}}]`, "info:").stdout.slice(0, 6), size = f => run(f, "-format", "%wx%h", "info:").stdout
        // red | green over blue | white
        run("-size", "40x20", "xc:#ff0000", "-fill", "#00ff00", "-draw", "rectangle 20,0 39,9", "-fill", "#0000ff", "-draw", "rectangle 0,10 19,19", "-fill", "#ffffff", "-draw", "rectangle 20,10 39,19", src)
        const before = readFileSync(src), to = n => join(dir, "edits", n)
        check("a quarter turn to the right", edit(src, to("t.png"), "--turn", "90").status === 0 && size(to("t.png")) === "20x40" && px(to("t.png"), 2, 2) === "0000FF" && px(to("t.png"), 17, 2) === "FF0000")
        check("turned first, then mirrored", edit(src, to("tf.png"), "--turn", "90", "--flip").status === 0 && px(to("tf.png"), 2, 2) === "FF0000" && px(to("tf.png"), 17, 2) === "0000FF")
        check("the crop is cut from the turned picture", edit(src, to("c.png"), "--turn", "90", "--crop", "0.5,0,0.5,0.5").status === 0 && size(to("c.png")) === "10x20" && px(to("c.png"), 5, 5) === "FF0000", size(to("c.png")))
        const kept = readFileSync(to("c.png")), again = edit(src, to("c.png"), "--flip")
        check("a file that is there is never replaced", again.status !== 0 && again.stderr.includes("already") && readFileSync(to("c.png")).equals(kept))
        check("the original is untouched", readFileSync(src).equals(before))
        check("a crop of nothing is refused", edit(src, to("n.png"), "--crop", "1,1,0,0").status !== 0 && !existsSync(to("n.png")))
        const said = spawnSync(tool("image-details.sh"), [src], { env, encoding: "utf8" }).stdout
        check("details name the format and leave out what is not there", /^format\tPNG/m.test(said) && !/^camera/m.test(said), said)
    } else console.log("note: no ImageMagick here, so turning, mirroring and cropping were not tried")
} finally { rmSync(dir, { recursive: true, force: true }) }
console.log(fails ? fails + " failed" : "studio viewer checks passed")
process.exit(fails ? 1 : 0)
