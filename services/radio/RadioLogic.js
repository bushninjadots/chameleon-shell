.pragma library
// RadioLogic — what RadioService and the radio panel work out from Systemma FM's remote control (JSON lines).

var EMPTY = { on: false, starting: false, error: "", f: 88.1, station: "", name: "", line: "", fact: "", speaking: false, advert: false,
    phone: null, note: "", recording: false, records: false, songs: 0, ears: false, vol: 0.8, alert: null, flash: false, met: [] }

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

// how far the picture has come apart: 0 on a clear station (or with the radio off), 1 only static. In the middle of the static
// there is someone after all, "null", who is never quite clear
function adrift(st, stations) {
    if (!st.on || !(stations || []).length) return 0
    if (st.station === "null") return 0.3
    return Math.max(0, Math.min(1, (Math.abs(nearest(stations, st.f).f - st.f) - 0.18) / 0.7))
}

// the station went quiet: the dial, the volume and what you have found stay as they were
function asleep(st) { return Object.assign({}, EMPTY, { f: st.f, vol: st.vol, met: st.met, songs: st.songs, records: st.records, ears: st.ears }) }

// what the station wrote down for next time (its remote.json), for as long as it sleeps: the dial, the volume, what you have found
function remembered(text) {
    var k
    try { k = JSON.parse(text) } catch (e) { return null }
    if (!k || typeof k !== "object" || typeof k.f !== "number") return null
    return Object.assign({}, EMPTY, { f: k.f, vol: typeof k.vol === "number" ? k.vol : EMPTY.vol, records: k.records === true, met: Array.isArray(k.met) ? k.met : [] })
}

// the state in a word or two, for the bar's tip and the panel's lamp
function status(st, link, loose) {
    if (link === "off") return qsTr("Switched off")
    if (link === "busy") return qsTr("Setting up")
    if (link === "setup") return qsTr("First time")
    if (link === "failed") return qsTr("No answer")
    if (link === "asleep") return qsTr("Off")
    if (link !== "ok") return qsTr("Connecting")
    if (st.error) return qsTr("No sound")
    if (!st.on) return qsTr("Off")
    if (st.starting) return qsTr("Warming up")
    if (loose > 0) return qsTr("Static")
    return st.advert ? qsTr("Adverts") : qsTr("On air")
}

// ── setting up (integrations/radio/station.sh) ──
var VERSION = 13      // the station this shell brings: VERSION in integrations/radio/systemma_fm/__init__.py
function stale(hello) { return (hello.version || 0) < VERSION }
function step(line) { var m = /^STEP (.+)$/.exec(line); return m ? m[1] : "" }
function linkAfter(code) { return code === 3 ? "setup" : "failed" }

// "station.sh size": bytes on the disk, and which parts are here
function files(text) { var p = String(text).trim().split(/\s+/); return { bytes: Number(p[0]) || 0, voices: p[1] === "1", ears: p[2] === "1", ai: p[3] === "1" } }
// how much the radio takes on the disk, in words; "" for next to nothing
function size(bytes) { return bytes >= 1e9 ? qsTr("%1 GB").arg((bytes / 1e9).toFixed(1)) : bytes >= 1e6 ? qsTr("%1 MB").arg(Math.round(bytes / 1e6)) : "" }

// waits between tries to reach a transmitter that fell over while it played, then no more until someone asks again
function retryMs(tries) { return tries < 6 ? 2000 * Math.pow(2, tries) : -1 }

// ── the hosts: modules/radio/hosts/<id>.png, three pictures under each other, mouth shut to open ──
var HOSTS = ["colonel", "dub", "gail", "hop", "engine", "talk", "synth", "max", "null"]
function portrait(who) { return HOSTS.indexOf(who) >= 0 ? who : "null" }
function mouth(level) { return level > 0.55 ? 2 : level > 0.12 ? 1 : 0 }
