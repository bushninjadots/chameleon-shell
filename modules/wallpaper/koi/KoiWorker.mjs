// KoiWorker — the pond's simulation in a WorkerScript thread, one per screen (KoiPond.qml).
// Ported from ASCII Koi by pursurer — https://github.com/pursurer/ascii-koi (MIT licence, see LICENSE-ascii-koi beside
// this file). Technique informed by stackedlol/ascii-sharks (MIT). Changes for Chameleon: ES modules run in a WorkerScript,
// a glyph atlas on QML Context2D, Theme colours, no clock/title.
// Two paths. gpu (the usual): koi-pond.frag draws the koi and the water, so a tick is the simulation, each koi's spine
// (KoiGpu.koi) and the wake / rings / drops cells. Software renderer (no ShaderEffect): KoiRaster turns every koi into
// cells, KoiScene encodes them and the caustic net, KoiPaint replays them on two Canvases.
// In:  { cmd: "init", w, h, cw, ch, most, water, ink, dark, cfg, gpu }   new pond (also on a new size, cell or palette)
//      { cmd: "tick", dt, stride, waterRows }   advance by dt (fixed steps), reply with a frame (stride / waterRows:
//                                               software path only: re-sample each koi every stride ticks, caustic rows)
//      { cmd: "paw" | "feed" | "startle" | "notice", x, y, n }    an event at the current simulation time
// Out: gpu after init: { lut } (KoiGpu.lut, the markings); per tick { frame, koi + rings (gpu) | water, ms, ph, busy }
//      ms = the worker's own time for the tick, ph = [simulate, raster or spines, water, encode] ms
import { advance, busy, create, feed, notice, poke, reset, resize, startle } from "./KoiEngine.mjs"
import { frame as rasterFrame } from "./KoiRaster.mjs"
import { encode, waterStep } from "./KoiScene.mjs"
import { palette } from "./KoiPaint.mjs"
import { koi as koiPose, lut, rings } from "./KoiGpu.mjs"

let pond = null, gpu = false

function init(m) {
    const keep = pond && pond.most === m.most ? pond : null
    const p = keep || create({ most: m.most })
    const fresh = !keep || !p.fish.length
    resize(p, m.w, m.h, m.cw, m.ch)
    p.P = palette(m.water, m.ink, m.dark, m.cfg)
    p.causBuf = null
    if (fresh) reset(p)
    pond = p
    gpu = m.gpu === true
    if (gpu) WorkerScript.sendMessage({ lut: lut(p) })
}

WorkerScript.onMessage = function (m) {
    if (!m) return
    if (m.cmd === "init") { init(m); return }
    if (!pond) return
    if (m.cmd === "paw") poke(pond, m.x, m.y)
    else if (m.cmd === "feed") feed(pond, m.x, m.y, m.n || 0)
    else if (m.cmd === "startle") startle(pond, m.x, m.y, m.n)
    else if (m.cmd === "notice") notice(pond, m.x, m.y)
    else if (m.cmd === "tick") {
        const a = Date.now()
        advance(pond, m.dt)
        const b = Date.now()
        if (gpu) {
            const k = koiPose(pond), r = pond.rings.length ? rings(pond) : null
            const c = Date.now()
            rasterFrame(pond, 1, true)
            const out = encode(pond, true)
            const e = Date.now()
            WorkerScript.sendMessage({ frame: out, koi: k, rings: r, busy: busy(pond), ms: e - a, ph: [b - a, c - b, 0, e - c] })
            return
        }
        rasterFrame(pond, m.stride)
        const c = Date.now()
        const water = waterStep(pond, m.waterRows)
        const d = Date.now()
        const out = encode(pond)
        const e = Date.now()
        WorkerScript.sendMessage({ frame: out, water: water, busy: busy(pond), ms: e - a, ph: [b - a, c - b, d - c, e - d] })
    }
}
