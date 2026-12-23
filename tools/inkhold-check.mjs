#!/usr/bin/env node
// inkhold-check — Inkhold, pictures that cross the screen as ink (services/InkFlight.qml, modules/inkfx/InkFlight*.qml): the boxes
// and pictures StashPlacement.js works out, that the shader's uniforms all have a property behind them, what stash-box.py answers
// to a folder and a paste, and that everything which hides something until its ink lands also has a way to show it again.
import { mkdtempSync, mkdirSync, rmSync, writeFileSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }
const eq = (a, b, msg) => ok(JSON.stringify(a) === JSON.stringify(b), msg + ": " + JSON.stringify(a))
const read = p => readFileSync(join(root, p), "utf8")

// ── boxes and pictures ──
{
    const P = {}
    vm.runInNewContext(read("modules/stash/StashPlacement.js").replace(/^\.pragma.*$/m, "") + "\n;Object.assign(P, { TILE, faceKind, faceText, fileFace, fit, onScreen, tileRect })",
        { P, Qt: { rect: (x, y, width, height) => ({ x, y, width, height }) } })
    const screens = [{ name: "A", x: 0, y: 0, width: 1920, height: 1080 }, { name: "B", x: -1280, y: 200, width: 1280, height: 720 }]
    eq(P.onScreen("100,50 300x200", screens), { screen: "A", rect: { x: 100, y: 50, width: 300, height: 200 } }, "a shot on the first screen")
    eq(P.onScreen("-1000,300 300x200", screens), { screen: "B", rect: { x: 280, y: 100, width: 300, height: 200 } }, "a shot on a screen left of it")
    ok(P.onScreen("", screens) === null && P.onScreen("5000,0 10x10", screens) === null && P.onScreen("0,0 0x10", screens) === null, "nowhere")
    eq(P.fit(200, 100, { x: 0, y: 0, width: 100, height: 100 }), { x: 0, y: 25, width: 100, height: 50 }, "a wide picture in a square")
    eq(P.fit(0, 0, { x: 1, y: 2, width: 3, height: 4 }), { x: 1, y: 2, width: 3, height: 4 }, "no picture: the whole box")
    const t = P.TILE
    eq(P.tileRect(4, 10, 20, 390, 3 * t.cell, 0), { x: 10 + 130 + t.pad, y: 20 + t.cell + t.pad, width: 130 - 2 * t.pad, height: t.picture }, "the fifth tile")
    ok(P.tileRect(9, 0, 0, 390, 3 * t.cell, 0) === null && P.tileRect(9, 0, 0, 390, 3 * t.cell, t.cell) !== null && P.tileRect(0, 0, 0, 390, 3 * t.cell, t.cell) === null && P.tileRect(-1, 0, 0, 390, 312, 0) === null, "tiles out of sight")
    const kinds = [["file", "a.png", "image/png"], ["file", "a.mp3", "audio/mpeg"], ["file", "a.tar.gz", ""], ["file", "a.pdf", "application/pdf"], ["link", "x", ""], ["text", "x", ""], ["folder", "x", ""]]
    eq(kinds.map(k => P.faceKind({ kind: k[0], name: k[1], mime: k[2] })), ["image", "audio", "archive", "file", "link", "text", "folder"], "what a face shows")
    ok(P.faceText({ kind: "link", value: "https://www.example.org/a?b" }) === "example.org" && P.faceText({ kind: "file", name: "a.pdf" }) === "PDF" && P.faceText({ kind: "file", name: "Makefile" }) === "", "and says")
    const f = P.fileFace("/home/a b/50% #1.JPG")
    ok(f.value === "file:///home/a%20b/50%25%20%231.JPG" && f.mime === "image/jpeg" && P.faceKind(f) === "image", "a path with odd letters: " + f.value)
}
// ── the shader's block and the item that fills it ──
{
    const item = read("modules/inkfx/InkFlightItem.qml")
    const names = [...read("components/shaders/inkhold.glsl").matchAll(/^\s+(?:mat4|vec[24]|float) (\w+);/gm)].map(m => m[1]).filter(n => !n.startsWith("qt_"))
    ok(names.length === 14, "uniforms: " + names.length)
    for (const n of names.concat("pic")) ok(new RegExp("readonly property \\w+ " + n + ":").test(item), "InkFlightItem has " + n)
}
// ── stash-box.py ──
{
    const dir = mkdtempSync(join(tmpdir(), "inkhold-"))
    try {
        mkdirSync(join(dir, "Folder")); mkdirSync(join(dir, "bin")); writeFileSync(join(dir, "a.txt"), "x")
        writeFileSync(join(dir, "bin/wl-paste"), "#!/bin/bash\n[[ \"$*\" == *list-types* ]] && echo text/plain || printf hello\n", { mode: 0o700 })
        const run = (args, input) => JSON.parse(spawnSync("python3", [join(root, "tools/stash-box.py"), ...args],
            { encoding: "utf8", input, env: { ...process.env, PATH: join(dir, "bin") + ":" + process.env.PATH, XDG_DATA_HOME: join(dir, "data") } }).stdout)
        const add = (...names) => run(["add"], JSON.stringify(names.map(n => ({ kind: "url", value: "file://" + join(dir, n) }))))
        const both = add("Folder", "a.txt")
        ok(both.saved.length === 1 && both.items.length === 1 && / is a folder\. /.test(both.errors[0]), "a folder is refused in words StashService knows: " + both.errors)
        ok(read("services/StashService.qml").includes("/ is a folder\\./"), "and it looks for them")
        const pasted = run(["paste"])
        ok(pasted.saved.length === 1 && pasted.saved[0].value === "hello", "a paste says what it saved")
        ok(run(["remove", pasted.saved[0].id]).items.length === 1, "removed")
    } finally { rmSync(dir, { recursive: true, force: true }) }
}
// ── nothing stays hidden ──
{
    const flight = read("services/InkFlight.qml")
    ok(/if \(!root\.able \|\|[^\n]*\{ done\(\); return 0 \}/.test(flight), "nothing can fly: done at once")
    ok(/onAbleChanged: if \(!root\.able\) root\.clear\(\)/.test(flight) && /all\.forEach\(f => f\.done\(\)\)/.test(flight), "cleared ink has landed")
    const ink = read("modules/stash/StashInk.qml")
    const holds = (ink.match(/StashService\.hold\(/g) || []).length, lands = (ink.match(/StashService\.landed\(/g) || []).length
    ok(holds === 3 && lands >= 6, "held tiles land: " + holds + " / " + lands)
    ok(/done: \(\) => \{ root\.pictureIn = true \}/.test(read("modules/CaptureToast.qml")) && /done: \(\) => \{ snipWin\.landed = true \}/.test(read("modules/essentials/PinnedSnipHost.qml")), "the preview and the pin come back")
}
if (failed) process.exit(1)
console.log("PASS inkhold-check")
