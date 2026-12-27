.pragma library
// DeckAuto — when a chain starts by itself (services/DeckChains.qml; checked by tools/deck-extras-check.mjs).
// chain.auto: "" (only when you say), "login", or "HH:MM"; chain.work: weekdays only.
// `ran` says what a chain last ran for: { id: "2026-12-27" } or { id: "login:<session>" }.

var LATE = 5      // minutes: a computer that was off or asleep at the time does not catch up hours later

function two(n) { return (n < 10 ? "0" : "") + n }
function dayOf(date) { return date.getFullYear() + "-" + two(date.getMonth() + 1) + "-" + two(date.getDate()) }

// "8:5", "830", "08.30" → "08:30" style, or "" when it is no time
function clock(text) {
    var m = /^\s*(\d{1,2})\s*[:.h]?\s*(\d{2})\s*$/.exec(String(text)) || /^\s*(\d{1,2})\s*$/.exec(String(text))
    if (!m) return ""
    var h = Number(m[1]), min = Number(m[2] || 0)
    return h < 24 && min < 60 ? two(h) + ":" + two(min) : ""
}

function minutes(auto) { return Number(auto.slice(0, 2)) * 60 + Number(auto.slice(3, 5)) }

// what this chain would run for right now, or ""
function key(chain, date, session) {
    if (chain.auto === "login") return "login:" + session
    if (!clock(chain.auto || "") || chain.work && (date.getDay() === 0 || date.getDay() === 6)) return ""
    var late = date.getHours() * 60 + date.getMinutes() - minutes(chain.auto)
    return late >= 0 && late <= LATE ? dayOf(date) : ""
}

function due(chains, date, ran, session) {
    return chains.filter(function (c) { var k = key(c, date, session); return k !== "" && ran[c.id] !== k })
}

function timed(chains) { return chains.some(function (c) { return c.auto && c.auto !== "login" }) }

function says(chain) {
    return !chain.auto ? "" : chain.auto === "login" ? "at login" : (chain.work ? "weekdays at " : "every day at ") + chain.auto
}
