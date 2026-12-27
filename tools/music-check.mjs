// music-check — Inkform Music: InkMath.js maths and tools/mpd.py protocol helpers (no MPD needed).
import { readFileSync } from "node:fs"
import vm from "node:vm"
import { execFileSync } from "node:child_process"
const root = new URL("..", import.meta.url).pathname
const src = readFileSync(root + "modules/music/InkMath.js", "utf8").replace(/^\.pragma library\s*/m, "")
const M = {}; vm.createContext(M); vm.runInContext(src, M)
let n = 0, bad = 0
function ok(name, cond, extra) { n++; if (cond) console.log("PASS " + name); else { bad++; console.log("FAIL " + name, extra === undefined ? "" : JSON.stringify(extra)) } }

const flat = new Array(32).fill(0), loud = new Array(32).fill(0).map((_, i) => i < 3 ? 1 : 0.2)
const b = M.bands(loud)
ok("bands split 32 bins into bass/mid/high", Math.abs(b.bass - 1) < 1e-9 && Math.abs(b.mid - 0.2) < 1e-9 && Math.abs(b.high - 0.2) < 1e-9, b)
ok("bands of an empty spectrum are 0", M.bands([]).bass === 0 && M.bands(null).high === 0)
ok("no spin when paused or reduced motion", M.targetOmega(false, 1, false) === 0 && M.targetOmega(true, 1, true) === 0)
ok("constant 0.45 rad/s with no bass", Math.abs(M.targetOmega(true, 0, false) - 0.45) < 1e-9)
let w = 0; for (let i = 0; i < 300; i++) w = M.stepOmega(w, 0.45, true, 1 / 60)
ok("spin-up converges to the target", Math.abs(w - 0.45) < 0.01, w)
let s = 0.45; for (let i = 0; i < 300; i++) s = M.stepOmega(s, 0, false, 1 / 60)
ok("spin-down decays toward 0", s < 0.05 && s >= 0, s)
const ramp = Array.from({ length: 32 }, (_, i) => i / 31)
ok("ring is mirrored (point i and n-i match)", M.ringLevel(ramp, 10, 180) === M.ringLevel(ramp, 170, 180))
ok("ring radius grows with level and bass", M.ringRadius(1, 100, 1) > M.ringRadius(1, 100, 0) && M.ringRadius(0, 100, 1) === 100)
ok("energy capped at 1.4", M.energy(5, 5) === 1.4)
let seed = 1; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647
const P = M.spawn([], 50, 0, 0.45, 170, flat, 0, 0.5, rnd)
ok("spawn makes n particles at the rim", P.length === 50 && P.every(p => p.r >= 170 && p.r <= 175), P[0])
M.spawn(P, 5000, 0, 0.45, 170, flat, 0, 0.5, rnd)
ok("particle count capped at CAP", P.length === M.CAP, P.length)
let segs = []; for (let i = 0; i < 400; i++) segs = M.step(P, 1 / 60, 0.45, 170, 500, 500, null)
ok("particles die out (life ≤ 4 s)", P.length === 0 && segs.length === 0, P.length)
const Q = M.spawn([], 1, 0, 0, 170, flat, 0, 0, () => 0.5)
const r0 = Q[0].r; M.step(Q, 1 / 60, 0, 170, 0, 0, null)
ok("particles move outward", Q[0].r > r0)
const Q2 = M.spawn([], 1, 0, 0, 170, flat, 0, 0, () => 0.5), q2r = Q2[0].r
M.step(Q2, 1 / 60, 0, 170, 0, 0, { x: Math.cos(Q2[0].a) * (q2r - 20), y: Math.sin(Q2[0].a) * (q2r - 20) })
const Q3 = M.spawn([], 1, 0, 0, 170, flat, 0, 0, () => 0.5); M.step(Q3, 1 / 60, 0, 170, 0, 0, null)
ok("pointer just inside pushes a particle further out", Q2[0].r > Q3[0].r, [Q2[0].r, Q3[0].r])
ok("fmt", M.fmt(0) === "0:00" && M.fmt(65.9) === "1:05" && M.fmt(-3) === "0:00" && M.fmtLong(3725) === "1 h 2 min" && M.fmtLong(600) === "10 min")
ok("angleDelta unwraps across ±pi", Math.abs(M.angleDelta(0, 0, -1, 0.01, -1, -0.01) - 0.02) < 1e-3)

// mpd.py: quoting and song splitting, imported without a server
const py = "import importlib.util as u, json; s=u.spec_from_file_location('m', '" + root + "tools/mpd.py'); m=u.module_from_spec(s); s.loader.exec_module(m);" +
    "print(json.dumps([m.quote('a\"b\\\\c'), m.songs([('file','x'),('Title','T'),('Pos','3'),('file','y')]), m.track({'file':'dir/05 Song.flac','Pos':'2','Id':'9','duration':'61.26'})]))"
const r = JSON.parse(execFileSync("python3", ["-I", "-c", py]).toString())
ok("mpd.py quotes \" and \\ for the protocol", r[0] === '"a\\"b\\\\c"', r[0])
ok("mpd.py splits songs at file keys", r[1].length === 2 && r[1][0].Title === "T" && r[1][1].file === "y", r[1])
ok("mpd.py track falls back to the file name (track number dropped, R-6) and parses pos/id/time", r[2].title === "Song" && r[2].pos === 2 && r[2].id === 9 && r[2].time === 61.3, r[2])

const mprisSrc = readFileSync(root + "services/MprisService.qml", "utf8")
const mpdSrc = readFileSync(root + "services/MpdService.qml", "utf8")
ok("MprisService prefers localArtHint over _mprisArt", /readonly property url artUrl:\s*localArtHint \|\| _mprisArt \|\| _coverArt/.test(mprisSrc))
ok("MprisService suppresses stale _mprisArt when localArtMissing", /readonly property string _mprisArt:\s*\(untagged \|\| localArtMissing\) \? ""/.test(mprisSrc))
ok("MprisService clears cached file art on postTrackChanged", /function onPostTrackChanged\(\) \{ media\.forgetArt\(/.test(mprisSrc))
ok("MpdService clears localMeta/localArtHint/localArtMissing on destruction",
    /MprisService\.localArtHint = ""/.test(mpdSrc) && /MprisService\.localArtMissing = false/.test(mpdSrc) && /MprisService\.localMeta = null/.test(mpdSrc))
ok("MpdService goes on from the song at hand when the music window closes",
    /else if \(metaActive\) \{[\s\S]*?_meta = window\.find\([^\n]*\n\s*refreshCurrent\(\)/.test(mpdSrc))
console.log(bad ? "music-check: " + bad + "/" + n + " FAILED" : "music-check: " + n + "/" + n + " checks passed")
process.exit(bad ? 1 : 0)
