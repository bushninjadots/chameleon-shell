.pragma library
// RadioLogic — what RadioService and the radio panel work out from Systemma FM's remote control (JSON lines).

var EMPTY = { on: false, starting: false, error: "", f: 88.1, station: "", name: "", line: "", fact: "", speaking: false, advert: false,
    phone: null, note: "", recording: false, records: false, songs: 0, ears: false, vol: 0.8, alert: null, met: [] }

// one line from the socket: { kind: "state" | "level" | "hello" | "log", data } or null for anything else
function parse(line) {
    var m
    try { m = JSON.parse(line) } catch (e) { return null }
    if (!m || typeof m !== "object") return null
    if (m.state && typeof m.state === "object") return { kind: "state", data: Object.assign({}, EMPTY, m.state) }
    if (typeof m.level === "number") return { kind: "level", data: Math.max(0, Math.min(1, m.level)) }
    if (m.hello && Array.isArray(m.hello.stations)) return { kind: "hello", data: m.hello }
    if (Array.isArray(m.log)) return { kind: "log", data: m.log }
    return null
}

function freq(f) { return (Number(f) || 0).toFixed(1) }

function nearest(stations, f) {
    var best = null
    for (var i = 0; i < (stations || []).length; i++) if (!best || Math.abs(stations[i].f - f) < Math.abs(best.f - f)) best = stations[i]
    return best
}

// the dial: a frequency's place on a strip of `width` px, and back again (0.1 MHz steps)
function dialX(f, low, high, width) { return high > low ? (Math.max(low, Math.min(high, f)) - low) / (high - low) * width : 0 }
function dialF(x, low, high, width) { return width > 0 ? Math.round((low + Math.max(0, Math.min(1, x / width)) * (high - low)) * 10) / 10 : low }

// a station has a name only once you have found it
function title(station, met) { return !station ? "" : (met || []).indexOf(station.id) >= 0 ? station.name : qsTr("Something is there") }

// how far the dial is from a clear station: 0 on it (or with the radio off), 1 only static
function adrift(st, stations) {
    if (!st.on || st.station || !(stations || []).length) return 0
    return Math.max(0, Math.min(1, (Math.abs(nearest(stations, st.f).f - st.f) - 0.1) / 0.7))
}

// the station went quiet: the dial, the volume and what you have found stay as they were
function asleep(st) { return Object.assign({}, EMPTY, { f: st.f, vol: st.vol, met: st.met, songs: st.songs, records: st.records, ears: st.ears }) }

// the state in a word or two, for the bar's tip and the panel's lamp
function status(st, link, loose) {
    if (link === "missing") return qsTr("Not installed")
    if (link === "old") return qsTr("Needs an update")
    if (link !== "ok") return qsTr("Connecting")
    if (st.error) return qsTr("No sound")
    if (!st.on) return qsTr("Off")
    if (st.starting) return qsTr("Warming up")
    if (loose > 0) return qsTr("Static")
    return st.advert ? qsTr("Adverts") : qsTr("On air")
}

// what the exit code of `systemma-fm start` means. 2 is argparse not knowing the word: a version from before the remote
function linkAfterStart(code) { return code === 0 ? "ok" : code === 2 ? "old" : "failed" }

// waits between tries to reach a transmitter that is not there yet, then no more until someone asks again
function retryMs(tries) { return tries < 6 ? 2000 * Math.pow(2, tries) : -1 }

// ── portraits: modules/radio/hosts/<id>.png, three prints of 108 by 100 dots under each other ──
var HOSTS = ["colonel", "dub", "gail", "hop", "engine", "talk", "synth", "null"]
function portrait(who) { return HOSTS.indexOf(who) >= 0 ? who : "null" }     // nobody we know: the empty hood
function mouth(level) { return level > 0.55 ? 2 : level > 0.12 ? 1 : 0 }
// an image's bytes as its prints: one number a dot, its size 0-255, and 256 more in the second ink
function pages(rgba, each) {
    var out = [[], [], []]
    for (var i = 0; i < each * 3; i++) out[Math.floor(i / each)].push(rgba[i * 4] + (rgba[i * 4 + 1] > 127 ? 256 : 0))
    return out
}
// the dots to draw to get from one print to another: [{ x, y, r (0..1 of half a cell), second }]. A big dot spills over its
// neighbours, so the ring of cells around a change is drawn again too
function dots(from, to, w) {
    var out = [], n = (to || []).length
    function same(i) {
        for (var y = -1; y <= 1; y++) for (var x = -1; x <= 1; x++) {
            var col = i % w + x, j = i + y * w + x
            if (col >= 0 && col < w && j >= 0 && j < n && from[j] !== to[j]) return false
        }
        return true
    }
    for (var i = 0; i < n; i++) {
        if (from && same(i)) continue
        out.push({ x: i % w, y: Math.floor(i / w), r: Math.sqrt((to[i] & 255) / 255), second: to[i] > 255 })
    }
    return out
}
