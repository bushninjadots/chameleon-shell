.pragma library

// LauncherCommands — local, deterministic launcher commands. No eval, no network.
//   = 2+2*3        arithmetic
//   # 10 cm in in  length / mass / temperature
//   : wave         emoji search (data/emojis.json)

var units = {
    length: { mm: 0.001, cm: 0.01, m: 1, km: 1000, in: 0.0254, ft: 0.3048, yd: 0.9144, mi: 1609.344 },
    mass: { mg: 0.000001, g: 0.001, kg: 1, oz: 0.028349523125, lb: 0.45359237 }
}
var unitKind = {}
for (var kind in units)
    for (var unit in units[kind]) unitKind[unit] = kind

function trimNum(n) {
    if (!isFinite(n)) return ""
    var s = String(Math.round(n * 1e6) / 1e6)
    return s === "-0" ? "0" : s
}

// Recursive-descent arithmetic: + - * / % and parentheses. Returns null on invalid input.
function evaluate(expression) {
    var s = String(expression || "").replace(/\s+/g, "")
    if (!s) return null
    var i = 0
    function factor() {
        if (s[i] === "(") { i++; var v = expr(); if (s[i] !== ")") throw new Error(")"); i++; return v }
        if (s[i] === "-") { i++; return -factor() }
        if (s[i] === "+") { i++; return factor() }
        var start = i
        while (i < s.length && /[0-9.]/.test(s[i])) i++
        if (start === i) throw new Error("number")
        var n = Number(s.slice(start, i))
        if (!isFinite(n)) throw new Error("number")
        return n
    }
    function term() {
        var v = factor()
        while (i < s.length) {
            if (s[i] === "*") { i++; v *= factor() }
            else if (s[i] === "/") { i++; var d = factor(); if (d === 0) throw new Error("div0"); v /= d }
            else if (s[i] === "%") { i++; var m = factor(); if (m === 0) throw new Error("div0"); v %= m }
            else break
        }
        return v
    }
    function expr() {
        var v = term()
        while (i < s.length) {
            if (s[i] === "+") { i++; v += term() }
            else if (s[i] === "-") { i++; v -= term() }
            else break
        }
        return v
    }
    try {
        var out = expr()
        if (i !== s.length || !isFinite(out)) return null
        return out
    } catch (e) { return null }
}

function toC(v, u) {
    if (u === "c") return v
    if (u === "f") return (v - 32) * 5 / 9
    if (u === "k") return v - 273.15
    return null
}
function fromC(c, u) {
    if (u === "c") return c
    if (u === "f") return c * 9 / 5 + 32
    if (u === "k") return c + 273.15
    return null
}

// # 10 cm in in -> { value: "3.937", unit: "in" }
function convert(query) {
    var m = String(query || "").match(/^#\s*(-?(?:\d+(?:\.\d+)?|\.\d+))\s*([a-zA-Z]+)\s*(?:in|to|->)\s*([a-zA-Z]+)\s*$/i)
    if (!m) return null
    var value = Number(m[1])
    var from = m[2].toLowerCase()
    var to = m[3].toLowerCase()
    var tempFrom = from === "c" || from === "f" || from === "k"
    var tempTo = to === "c" || to === "f" || to === "k"
    if (tempFrom || tempTo) {
        if (!tempFrom || !tempTo) return null
        var c = toC(value, from)
        var out = fromC(c, to)
        return { value: trimNum(out), unit: to }
    }
    var k = unitKind[from]
    if (!k || unitKind[to] !== k) return null
    return { value: trimNum(value * units[k][from] / units[k][to]), unit: to }
}

function emojiRows(query, data) {
    var q = String(query || "").replace(/^:/, "").trim().toLowerCase()
    if (!q) return []
    var list = Array.isArray(data) ? data : []
    var hits = []
    for (var i = 0; i < list.length; i++) {
        var e = list[i]
        if (!e || !e.emoji) continue
        var name = String(e.name || "").toLowerCase()
        var keys = Array.isArray(e.keywords) ? e.keywords.join(" ").toLowerCase() : ""
        var score = -1
        if (name === q) score = 1000
        else if (name.indexOf(q) === 0) score = 800
        else if (name.indexOf(q) > 0) score = 600
        else if (keys.indexOf(q) >= 0) score = 400
        if (score > 0) hits.push({ e: e, score: score })
    }
    hits.sort(function (a, b) { return b.score - a.score })
    var out = []
    for (var j = 0; j < hits.length && out.length < 8; j++)
        out.push({ smart: true, command: true, kind: "EMOJI", name: hits[j].e.emoji, sub: hits[j].e.name, value: hits[j].e.emoji })
    return out
}

function rows(query, data) {
    var q = String(query || "")
    if (q.charAt(0) === "=") {
        var expr = q.slice(1).trim()
        if (!expr) return [{ smart: true, command: true, kind: "INFO", name: "Type an expression", sub: "= 2+2*3", value: "" }]
        var v = evaluate(expr)
        if (v === null) return [{ smart: true, command: true, kind: "WARN", name: "Invalid expression", sub: expr, value: "" }]
        return [{ smart: true, command: true, kind: "CALC", name: trimNum(v), sub: "= " + expr, value: trimNum(v) }]
    }
    if (q.charAt(0) === "#") {
        var c = convert(q)
        if (!c) return [{ smart: true, command: true, kind: "WARN", name: "Use # 10 cm in in", sub: "length / mass / temperature", value: "" }]
        return [{ smart: true, command: true, kind: "UNIT", name: c.value + " " + c.unit, sub: q, value: c.value + " " + c.unit }]
    }
    if (q.charAt(0) === ":") {
        var em = emojiRows(q, data)
        if (em.length) return em
        return [{ smart: true, command: true, kind: "INFO", name: "Type an emoji name", sub: ": wave", value: "" }]
    }
    return []
}
