#!/usr/bin/env node
// wall-ink-check — services/theme/WallInk.js: words, accents and shades in the wallpaper's own hue, always readable.
// Run: node tools/wall-ink-check.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url)), read = f => readFileSync(root + f, "utf8")
const strip = s => s.replace(/^\.(pragma|import).*$/gm, "")
const load = (f, names, more = {}) => { const M = {}; vm.runInNewContext(strip(read(f)) + `\n;Object.assign(M, { ${names} })`, { M, Math, Number, ...more }); return M }
const Ok = load("services/theme/Oklch.js", "toOklch, fromOklch, hueDist"), C = load("services/theme/Contrast.js", "ratio, blend, foregroundPlan, widgetInk")
const W = load("services/theme/WallInk.js", "middle, tint, inks", { Ok })
let bad = 0
const ok = (name, pass, seen) => { if (!pass) bad++; console.log((pass ? "PASS " : "FAIL ") + name + (pass ? "" : " " + JSON.stringify(seen))) }

const walls = { pink: 0xc77b98, blue: 0x2255cc, green: 0x3a7d44, yellow: 0xffe04a, red: 0xff0000, teal: 0x0b3b3c }
for (const [name, n] of Object.entries(walls)) {
    const t = W.tint([n], [n])
    for (const light of [true, false]) {
        const k = W.inks(t, light), want = t.h
        ok(`${name}, ${light ? "light" : "dark"}: words and shade in the wallpaper's hue`, [k.text, k.shade, k.accent].every(c => { const o = Ok.toOklch(c); return o.c > 0.008 && Ok.hueDist(o.h, want) < 6 }), k)
        ok(`${name}, ${light ? "light" : "dark"}: words read on their shade`, C.ratio(k.text, k.shade) >= 7, C.ratio(k.text, k.shade))
        const white = { r: 1, g: 1, b: 1 }
        if (light) ok(`${name}: light words read over the shade even on white`, C.ratio(k.text, C.blend(k.shade, 0.8, white)) >= 4.5, C.ratio(k.text, C.blend(k.shade, 0.8, white)))
    }
}
const grey = W.inks(W.tint([0x808080, 0x202020], [0x808080]), true)
ok("a grey wallpaper gives neutral words", Ok.toOklch(grey.text).c < 0.002 && Ok.toOklch(grey.accent).c < 0.002, grey)
ok("a grey spot takes the rest of the wallpaper's hue", Ok.hueDist(W.tint([0x808080], [0x2255cc]).h, W.tint([0x2255cc], []).h) < 2)
ok("nothing under it: no colour, no crash", W.tint([], []).c === 0)
const frame = read("modules/widgets/WidgetFrame.qml")
ok("the widgets made of words share one shade, drawn by their frame", /wordy: \["lyrics", "games", "week", "songs", "wiki", "notes"\]/.test(frame) && /active: root\.letters !== null/.test(frame))
ok("the hard outline is left only where there is no shade", /contour: root\.plan\.contour && !shaded/.test(frame))
process.exit(bad ? 1 : 0)
