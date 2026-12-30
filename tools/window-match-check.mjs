#!/usr/bin/env node
// window-match-check — the frame and its widgets take the look of a window that fills the screen: which window that is and the
// strip it leaves (WindowFill.js), the colours made from what was read (WindowLook.js), the reader (window-look.py) and the wiring.
import { readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), src = p => readFileSync(root + p, "utf8")
function lib(path, names, box = {}) {
    vm.runInNewContext(src(path).replace(/^\.pragma library/m, "").replace(/^\.import .*$/gm, "") + "\n;__out = { " + names.join(", ") + " }", box)
    return box.__out
}
let failed = 0, n = 0
const ok = (name, cond, got) => { n++; if (!cond) { failed++; console.log("FAIL " + name + (got === undefined ? "" : " " + JSON.stringify(got))) } }

// ── which window has the display to itself ──
const F = lib("services/frame/WindowFill.js", ["AIR", "MOST", "alone", "strip", "pushed", "stays"])
const o = [16, 40, 1904, 1064], win = (w, h, more = {}) => ({ address: "0x1", at: [20, 44], size: [w, h], floating: false, fullscreen: 0, ...more })
ok("one that fills the room", F.alone([win(1880, 1016)], o, null)?.address === "0x1")
ok("two share it", F.alone([win(940, 1016), win(940, 1016)], o, null) === null)
ok("a small one does not fill it", F.alone([win(1200, 1016)], o, null) === null)
ok("a floating one is not it", F.alone([win(1880, 1016, { floating: true })], o, null) === null)
ok("a dialog over it changes nothing", F.alone([win(1880, 1016), win(500, 300, { floating: true })], o, null) !== null)
ok("it still fills the room beside its strip", F.alone([win(1590, 1016)], o, { edge: "right", size: 290 }) !== null)
ok("without that strip it would not", F.alone([win(1590, 1016)], o, null) === null)
ok("a maximised one among several", F.alone([win(940, 1016, { address: "0x2" }), win(1880, 1016, { fullscreen: 1 })], o, null)?.address === "0x1")
ok("real full screen is another case", F.alone([win(1920, 1080, { fullscreen: 2 })], o, null) === null)
ok("an empty desktop", F.alone([], o, null) === null)

// ── the strip ──
const shape = (w, h, edges = ["left", "right"]) => [{ w, h, edges }]
ok("as deep as the deepest widget, with air", JSON.stringify(F.strip({ a: { edge: "right" }, b: { edge: "right" } }, { a: shape(272, 176), b: shape(240, 200) }, o, [])) === JSON.stringify({ edge: "right", size: 272 + F.AIR }))
ok("where most of them live", F.strip({ a: { edge: "left" }, b: { edge: "right" }, c: { edge: "right" } }, { a: shape(200, 100), b: shape(200, 100), c: shape(200, 100) }, o, []).edge === "right")
ok("not where a bar is", F.strip({ a: { edge: "left" } }, { a: shape(200, 100) }, o, ["left"]) === null)
ok("never most of the screen", F.strip({ a: { edge: "left" } }, { a: shape(900, 100) }, o, []) === null)
ok("a smaller shape is taken instead", F.strip({ a: { edge: "left" } }, { a: shape(900, 100).concat(shape(260, 300)) }, o, []).size === 260 + F.AIR)

// ── over full screen ──
ok("pushed against its edge", F.pushed({ x: 1919, y: 500 }, 1920, 1080, ["right"]) && !F.pushed({ x: 1900, y: 500 }, 1920, 1080, ["right"]) && !F.pushed({ x: 0, y: 500 }, 1920, 1080, ["right"]))
ok("no pointer, no push", F.pushed(null, 1920, 1080, ["right"]) === false)
ok("stays while the pointer is on a widget", F.stays({ x: 1700, y: 500 }, 1920, 1080, ["right"], [{ x: 1650, y: 400, w: 270, h: 200 }]) && !F.stays({ x: 900, y: 500 }, 1920, 1080, ["right"], [{ x: 1650, y: 400, w: 270, h: 200 }]))

// ── the colours ──
const Contrast = lib("services/theme/Contrast.js", [...src("services/theme/Contrast.js").matchAll(/^function (\w+)/gm)].map(m => m[1]), { Math })
const OK = lib("services/theme/Oklch.js", [...src("services/theme/Oklch.js").matchAll(/^function (\w+)/gm)].map(m => m[1]), { Math })
const L = lib("services/theme/WindowLook.js", ["parse", "palette"], { Contrast, OK, parseInt })
ok("rubbish is not a look", L.parse("") === null && L.parse("{}") === null && L.parse('{"paper":"red","ink":"#ffffff","accent":"#ffffff"}') === null)
const lin = v => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4, lum = c => 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
const ratio = (a, b) => (Math.max(lum(a), lum(b)) + 0.05) / (Math.min(lum(a), lum(b)) + 0.05)
const status = { nominal: { r: 0.24, g: 0.81, b: 0.56, a: 1 }, warning: { r: 0.96, g: 0.77, b: 0.09, a: 1 } }
let seed = 11
const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647, hex = () => "#" + [0, 0, 0].map(() => Math.floor(rnd() * 256).toString(16).padStart(2, "0")).join("")
for (let i = 0; i < 400; i++) {
    const read = L.parse(JSON.stringify({ paper: hex(), ink: hex(), accent: hex(), light: rnd() > 0.5, busy: false })), p = L.palette(read, status)
    // whatever a window is made of, text and marks can be read on all three grounds (a mid grey allows a little less)
    const best = Math.min(...p.colours.slice(0, 3).map(g => Math.max(ratio(g, { r: 0, g: 0, b: 0 }), ratio(g, { r: 1, g: 1, b: 1 }))))
    const low = Math.min(...p.colours.slice(4).flatMap(c => p.colours.slice(0, 3).map(g => ratio(c, g))))
    if (p.colours.length !== 12 || low < Math.min(4.4, best - 0.6)) { ok("readable on " + JSON.stringify(read), false, [low, best]); break }
}
ok("the frame is exactly the window's paper", (c => Math.round(c.r * 255) === 0x1a && Math.round(c.b * 255) === 0x2e)(L.palette(L.parse('{"paper":"#1a1b2e","ink":"#c6cdf0","accent":"#a88bfa"}'), status).colours[0]))

// ── the reader ── on pictures made here: a dark editor, a light page, noise
const py = spawnSync("python3", ["-I", "-c", `
import importlib.util, json, random, sys
spec = importlib.util.spec_from_file_location("look", sys.argv[1]); m = importlib.util.module_from_spec(spec); sys.dont_write_bytecode = True; spec.loader.exec_module(m)
W, H = 600, 360
def pic(paper, marks):
    px = bytearray(bytes(paper) * (W * H))
    for (x, y, w, h, c) in marks:
        for j in range(y, y + h): px[(j * W + x) * 3:(j * W + x + w) * 3] = bytes(c) * w
    return m.look(*m.read_ppm(b"P6\\n%d %d\\n255\\n" % (W, H) + bytes(px)))
random.seed(4)
faint, strong, pop = (0x8f, 0x97, 0xc4), (0xc6, 0xcd, 0xf0), (0xa8, 0x8b, 0xfa)
out = [pic((0x1a, 0x1b, 0x2e), [(60, 60, 300, 12, faint), (60, 100, 300, 10, strong), (60, 160, 60, 30, pop)]),
       pic((0xfa, 0xf6, 0xee), [(60, 60, 300, 12, (0x2a, 0x24, 0x20)), (60, 160, 60, 30, (0x1d, 0x6b, 0x4f))]),
       pic((0, 0, 0), [(x, y, 20, 20, tuple(random.randrange(256) for _ in range(3))) for x in range(0, 600, 20) for y in range(0, 360, 20)])]
def ours(marks, out):
    px = bytearray(bytes((0x1a, 0x1b, 0x2e)) * (W * H))
    for (x, y, w, h, c) in marks:
        for j in range(y, y + h): px[(j * W + x) * 3:(j * W + x + w) * 3] = bytes(c) * w
    return m.look(*m.read_ppm(b"P6\\n%d %d\\n255\\n" % (W, H) + bytes(px)), out)
out.append(ours([(60, 100, 300, 10, strong), (60, 160, 60, 30, pop), (400, 0, 200, 360, (0xff, 0x20, 0x10))], [(400, 0, 600, 360)]))
try: m.read_ppm(b"P6\\n9 9\\n255\\nabc"); out.append("read a cut picture")
except ValueError: pass
print(json.dumps(out))`, root + "tools/window-look.py"], { encoding: "utf8" })
const looks = py.status === 0 ? JSON.parse(py.stdout) : []
ok("the reader runs", looks.length === 4, py.stderr || looks)
if (looks.length === 4) {
    ok("a dark window: paper, the strong writing, its colour", looks[0].paper === "#1a1b2e" && looks[0].ink === "#c6cdf0" && looks[0].accent === "#a88bfa" && !looks[0].light && !looks[0].busy, looks[0])
    ok("a light page", looks[1].paper === "#faf6ee" && looks[1].ink === "#2a2420" && looks[1].accent === "#1d6b4f" && looks[1].light && !looks[1].busy, looks[1])
    ok("a rim of many colours is busy", looks[2].busy === true, looks[2])
    ok("our own widgets over it are left out", looks[3].paper === "#1a1b2e" && looks[3].accent === "#a88bfa" && !looks[3].busy, looks[3])
}
ok("wrong words are refused", spawnSync("python3", [root + "tools/window-look.py", "0,0 1x1; reboot"]).status === 64)

// ── the wiring ──
const reader = src("tools/window-look.py"), match = src("services/WindowMatch.qml"), over = src("modules/widgets/frame/FrameOver.qml"), layer = src("modules/ScreenBezelLayer.qml"), theme = src("services/Theme.qml")
ok("the picture is never written down", !/open\(|tempfile|\.save\(/.test(reader) && /"-"\]/.test(reader))
ok("only plain window addresses reach Hyprland", match.includes("/^0x[0-9a-f]+$/i.test(a)"))
ok("a window gets its own edge back", /onDestruction: _strip\(""\)/.test(match) && match.includes('"unset", "unset", "unset"'))
ok("never over a game", /may:.*!GameService\.playing/.test(over) && /watching: may &&/.test(over) && /steady: may &&/.test(over))
ok("no window of ours over a film until it is asked for", /visible: root\.open && boxes/.test(over) && /open = true/.test(over) && over.split("open = true").length === 2)
ok("a window keeps its whole width unless a strip is chosen", /seat !== "beside"/.test(src("modules/widgets/frame/FramePanels.qml")) && /seat: "over"/.test(src("services/state/HudState.qml")))
ok("the widgets let the pointer through", /regions: root\.aside \|\| root\.yielding \|\| !root\.out \? \[\]/.test(over))
ok("the soft patches stay off the bars", /x: contour\.x0 - win\.area\.x;[^\n]*\n\s*clip: true\s*Repeater \{\s*model: win\.boxes/.test(over))
ok("the picture is read as it is", !/"-s"/.test(reader))
ok("the widgets make way for an open panel", /yielding:.*notificationsOpen.*cornerPanels/.test(over) && /!root\.out \|\| root\.yielding \? 0/.test(over))
ok("our surface is no larger than the widgets", /implicitWidth: area\.width/.test(over))
ok("the pointer is heard for full screen", src("services/FrameSense.qml").includes("users + edgers + lights === 0"))
ok("a bar that reserves nothing is not moved by the strip", ["DynamicBar", "SideRailBar"].every(f => /exclusiveZone: .* : -1 /.test(src("modules/" + f + ".qml"))))
ok("the strip comes after the bars", /chameleon-frame-strip"\s*WlrLayershell\.layer: WlrLayer\.Overlay/.test(layer))
ok("the desktop keeps its own light and dark", ["services/Hypr.qml", "services/WallpaperService.qml", "services/LockModeSync.qml"].every(f => !/Theme\.isLight/.test(src(f))) && theme.includes("deskLight"))
ok("a title that never rests neither holds up the read nor starts one each time", /spot === _spot\) \{ if \(w && !w\.over\) _later/.test(match) && /Math\.min\(15000, root\._gap \* 2\)/.test(match))
ok("nothing is read on the lock screen or while a look is picked", /shown\[f\] && !tuning && !SystemActivityService\.locked/.test(match))
ok("the border light never saves a window's colours", src("services/hypr/BorderLight.qml").includes("|| Theme.look || home.running) return"))
ok("a scratchpad or a column out of sight does not count", /own\(screen\)[\s\S]{0,420}c\.workspace\?\.name === special[\s\S]{0,200}> 40/.test(src("services/WindowRoom.qml")))
const place = src("modules/customizer/WidgetPlaceSection.qml"), hud = src("services/state/HudState.qml")
ok("both have a switch", ["match", "overFull"].every(k => place.includes("frameWidgets." + k) && new RegExp(k + ": true").test(hud)))

console.log(failed ? failed + " of " + n + " failed" : "window-match: " + n + " checks passed")
process.exit(failed ? 1 : 0)
