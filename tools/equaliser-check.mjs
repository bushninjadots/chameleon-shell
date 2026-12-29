#!/usr/bin/env node
// equaliser-check — the player's equaliser: its sums (services/media/EqMath.js) and tools/equaliser.py with stand-ins for
// PipeWire's programs: what it starts, what it tells the filter while it runs, and that nothing stays behind.
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs"
import { spawn } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { hasProgram, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url)), read = p => readFileSync(join(root, p), "utf8")
let n = 0, failed = 0
const ok = (cond, name) => { n++; if (!cond) { failed++; console.log("FAIL " + name) } }
const near = (a, b, d) => Math.abs(a - b) <= d
const E = {}; vm.createContext(E); vm.runInContext(read("services/media/EqMath.js").replace(/^\.pragma library\s*/m, ""), E)
const at = (points, f) => E.curve(points, 2000)[Math.round(E.place(f) * 1999)], pairs = l => Object.fromEntries(l.flatMap((v, i) => i % 2 ? [] : [[v, l[i + 1]]]))

// ── the curve ──
ok(near(E.hz(0), 20, 1e-6) && near(E.hz(1), 20000, 1e-6) && near(E.place(E.hz(0.37)), 0.37, 1e-9), "from 20 Hz to 20 kHz and back")
ok(E.curve([], 50).every(v => v === 0) && E.room([]) === 0, "no points: a flat line, and nothing gets quieter")
ok(near(at([["hill", 1000, 8, 1]], 1000), 8, 0.02) && near(at([["hill", 1000, 8, 1]], 50), 0, 0.1), "a hill is as high as its number, and only there")
ok(near(at([["low", 100, 6, 0.7]], 20), 6, 0.3) && near(at([["low", 100, 6, 0.7]], 100), 3, 0.1) && near(at([["low", 100, 6, 0.7]], 5000), 0, 0.05), "all below: whole at the bottom, half at its point")
ok(near(at([["high", 5000, -6, 0.7]], 18000), -6, 0.4) && near(at([["high", 5000, -6, 0.7]], 5000), -3, 0.1), "all above does the same at the top")
ok(near(at([["cut", 100, 0, 0.707]], 100), -3, 0.1) && at([["cut", 100, 0, 0.707]], 25) < -20 && near(at([["top", 5000, 0, 0.707]], 5000), -3, 0.1) && at([["top", 5000, 0, 0.707]], 19000) < -20, "the cuts take away")
// measured with a real PipeWire 1.6.11 (tones through tools/equaliser.py, recorded behind it), dB
for (const [f, db] of [[40, 8.3], [80, 4.4], [330, -1.7], [1000, -12.0], [3000, -1.8], [10000, -4.6], [15000, -14.3]])
    ok(near(E.gain(E.filter(["low", 80, 9, 0.7], 48000), f, 48000) + E.gain(E.filter(["hill", 1000, -12, 1], 48000), f, 48000) + E.gain(E.filter(["top", 9000, 0, 0.7], 48000), f, 48000), db, 0.15), "the line is what PipeWire does at " + f + " Hz")

// ── points ──
ok(JSON.stringify(E.clean([["hill", 5, 40, 99], ["cut", 80, 9, 1], ["cut", 90, 0, 1], ["x", 1, 1, 1], ["hill", NaN, 1, 1], ["hill", 1], null])) === '[["hill",20,12,8],["cut",80,0,1]]', "bad points go, the rest stays inside the ends")
ok(E.clean("x").length === 0 && E.clean(undefined).length === 0 && E.clean(Array(40).fill(["hill", 100, 1, 1])).length === 8, "never more than there are filters")
ok(E.free([["low", 1, 1, 1]], -1, "low") === false && E.free([["low", 1, 1, 1]], 0, "low") === true, "one of each shelf, and a point may keep its own shape")
for (const p of E.PRESETS) ok(JSON.stringify(E.clean(p.points)) === JSON.stringify(p.points), p.id + " is made of good points")
{
    const c = pairs(E.controls([["hill", 900, 3, 1], ["hill", 200, -2, 2], ["top", 9000, 0, 0.7]])), flat = pairs(E.controls([]))
    ok(c["hill0:Freq"] === 900 && c["hill1:Gain"] === -2 && c["hill2:Freq"] === 0 && c["top:Freq"] === 9000 && c["low:Gain"] === 0, "each point has its filter, the others let everything through")
    ok(flat["top:Freq"] === 200000 && flat["pre:Mult"] === 1 && Object.keys(flat).length === 37 && Object.keys(c).length === 37, "a flat curve changes nothing, and every filter is told each time")
    ok(near(20 * Math.log10(c["pre:Mult"]), -Math.max(...E.curve([["hill", 900, 3, 1], ["hill", 200, -2, 2], ["top", 9000, 0, 0.7]], 128)), 1e-6), "as much quieter as the highest place is up")
}
{
    const freqs = [...Array(96).keys()].map(i => 25 * Math.pow(720, (i + 0.5) / 96)), slope = freqs.map(f => 0.6 * Math.pow(f / 25, -0.2))
    ok(E.even(slope, freqs).length === 0, "an even song stays as it is")
    const l = E.even(slope.map((v, i) => freqs[i] > 300 && freqs[i] < 550 ? v * 2.5 : v), freqs), h = l.find(p => p[1] === 400)
    ok(h && h[2] < -2 && l.every(p => Math.abs(p[2]) <= 6) && JSON.stringify(E.clean(l)) === JSON.stringify(l), "what sticks out comes down: " + JSON.stringify(l))
    ok(E.even(Array(96).fill(0), freqs) === null, "silence is nothing to go by")
}
{
    const d = []; E.pack(d, 0, 0.5); E.pack(d, 4, 7)
    ok(near((d[0] * 256 + d[1]) / 65535, 0.5, 1e-4) && d[4] === 255 && d[5] === 255 && d[7] === 255 && E.sayDb(-3) === "\u22123.0 dB" && E.sayHz(1200) === "1.2 kHz", "numbers in a picture, and in words")
}
const own = ["Chip", "Controls", "Dial", "Pane", "Picture", "Points", "Spectrum"].map(f => read(`modules/music/Eq${f}.qml`)).join("\n")
ok(!/FrameAnimation|component [A-Z]\w*:/.test(own), "nothing runs on every frame, and no inline components")
for (const l of ["record", "water", "glass"]) ok(existsSync(join(root, `components/shaders/player-eq-${l}.frag.qsb`)), l + " has its picture")
ok(/n\.name !== "chameleon_eq"/.test(read("services/AudioService.qml")) && /NAME = "chameleon_eq"/.test(read("tools/equaliser.py")), "it is no output of its own in the lists")

// ── the program ──
for (const p of ["python3", "setpriv"]) if (!hasProgram(p)) { if (failed) process.exit(1); skip(p + " is missing") }
const box = mkdtempSync(join(tmpdir(), "equaliser-")), bin = join(box, "bin"), run = join(box, "run")
mkdirSync(bin); mkdirSync(run)
const stub = (name, body) => { writeFileSync(join(bin, name), "#!/bin/bash\n" + body + "\n"); chmodSync(join(bin, name), 0o755) }
stub("pipewire", `cp "$2" "$BOX/conf"; echo $$ >> "$BOX/pids"; [ ! -e "$BOX/refuse" ] || exit 1; while [ ! -e "$BOX/die" ]; do sleep 0.05; done`)
stub("pw-cli", `echo $$ >> "$BOX/pids"; exec cat >> "$BOX/said"`)
const wait = ms => new Promise(r => setTimeout(r, ms))
const until = async test => { for (let i = 0; i < 100; i++) { if (test()) return true; await wait(50) } return false }
const start = () => {
    const p = spawn("python3", ["-I", join(root, "tools/equaliser.py")], { env: { PATH: bin + ":" + process.env.PATH, BOX: box, XDG_RUNTIME_DIR: run, LANG: "C.UTF-8" } })
    p.out = ""; p.err = ""; p.code = null
    p.stdout.on("data", d => p.out += d); p.stderr.on("data", d => p.err += d); p.on("exit", c => p.code = c); p.stdin.on("error", () => { })
    return p
}
const said = () => existsSync(join(box, "said")) ? readFileSync(join(box, "said"), "utf8") : ""
const gone = () => readFileSync(join(box, "pids"), "utf8").trim().split("\n").every(p => !existsSync("/proc/" + p))
try {
    let p = start()
    p.stdin.write(JSON.stringify(E.controls([["hill", 900, 3, 1]])) + "\n")
    ok(await until(() => p.out === "on\n"), "it says when the filter runs: " + p.err)
    const conf = readFileSync(join(box, "conf"), "utf8")
    ok(/name = hill0 label = bq_peaking control = \{ "Freq" = 900\.0+ "Q" = 1\.0+ "Gain" = 3\.0+ \}/.test(conf) && /name = top .*"Freq" = 200000/.test(conf), "it begins with the curve there is")
    ok(/filter\.smart = true/.test(conf) && /node\.name = "chameleon_eq" media\.class = Audio\/Sink/.test(conf) && (conf.match(/:Out"/g) || []).length === 12, "in front of the output in use, one filter after the other")
    p.stdin.write('["hill0:Gain", 5]\n["hill0:Gain", 6, "low:Freq", 80]\n')
    ok(await until(() => /set-param chameleon_eq Props \{ params = \[.*"hill0:Gain" 6\.0+.*\] \}/.test(said())), "a change reaches it while it runs")
    ok(await until(() => (said().match(/"hill0:Gain" 6/g) || []).length >= 2 && /"hill7:Freq"/.test(said())), "and once more, whole, when the hand rests")
    const before = said()
    p.stdin.write('nonsense\n["x:Gain", 1]\n["hill0:Gain", "1; quit"]\n["hill0:Gain"]\n["hill0:Gain", 1e999]\n[true, 1]\n')
    await wait(900)
    ok(said() === before && p.code === null, "what is no control goes nowhere")
    p.stdin.end()
    ok(await until(() => p.code !== null) && p.code === 0 && await until(gone) && readdirSync(run).length === 0, "it ends with the shell and leaves nothing behind")
    p = start(); p.stdin.write("[]\n"); await until(() => p.out === "on\n"); p.kill("SIGKILL")
    ok(await until(gone), "killed, its programs end too")
    p = start(); p.stdin.write("[]\n"); await until(() => p.out === "on\n"); writeFileSync(join(box, "die"), "")
    ok(await until(() => p.code !== null) && p.code === 1 && /PipeWire ended/.test(p.err), "PipeWire gone: it says so and ends")
    writeFileSync(join(box, "refuse"), "")
    p = start(); p.stdin.write("[]\n")
    ok(await until(() => p.code !== null) && p.code === 1 && p.out === "", "refused: it never says on")
} finally { rmSync(box, { recursive: true, force: true }) }
if (failed) process.exit(1)
console.log("PASS equaliser (" + n + ")")
