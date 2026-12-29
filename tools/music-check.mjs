// music-check — Inkform Music: InkMath.js bands and times, and tools/mpd.py protocol helpers (no MPD needed). Its pictures:
// tools/player-check.mjs.
import { readFileSync } from "node:fs"
import vm from "node:vm"
import { execFileSync } from "node:child_process"
const root = new URL("..", import.meta.url).pathname
const src = readFileSync(root + "modules/music/InkMath.js", "utf8").replace(/^\.pragma library\s*/m, "")
const M = {}; vm.createContext(M); vm.runInContext(src, M)
let n = 0, bad = 0
function ok(name, cond, extra) { n++; if (cond) console.log("PASS " + name); else { bad++; console.log("FAIL " + name, extra === undefined ? "" : JSON.stringify(extra)) } }

const loud = new Array(32).fill(0).map((_, i) => i < 3 ? 1 : 0.2)
const b = M.bands(loud)
ok("bands split 32 bins into bass/mid/high", Math.abs(b.bass - 1) < 1e-9 && Math.abs(b.mid - 0.2) < 1e-9 && Math.abs(b.high - 0.2) < 1e-9, b)
ok("bands of an empty spectrum are 0", M.bands([]).bass === 0 && M.bands(null).high === 0)
ok("times", M.fmt(61.9) === "1:01" && M.fmt(-3) === "0:00" && M.fmtLong(3700) === "1 h 1 min" && M.fmtLong(119) === "1 min")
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
