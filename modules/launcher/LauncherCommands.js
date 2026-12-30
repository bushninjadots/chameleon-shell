.pragma library

// LauncherCommands — local deterministic calculator, unit converter, emoji picker,
// file/folder path detector (~, /, file:), and live translation command parser (tr).

var units = {
    length: { mm: 0.001, cm: 0.01, m: 1, km: 1000, in: 0.0254, ft: 0.3048, yd: 0.9144, mi: 1609.344 },
    mass: { mg: 0.000001, g: 0.001, kg: 1, oz: 0.028349523125, lb: 0.45359237 },
    data: { b: 1, kb: 1024, mb: 1048576, gb: 1073741824, tb: 1099511627776 },
    volume: { ml: 0.001, l: 1, floz: 0.0295735, cup: 0.236588, gal: 3.78541 },
    speed: { mps: 1, kph: 0.27777778, kmh: 0.27777778, mph: 0.44704, kn: 0.514444 },
    time: { ms: 0.001, s: 1, min: 60, h: 3600, d: 86400 }
}
var unitKind = {}
for (var kind in units)
    for (var unit in units[kind]) unitKind[unit] = kind

var TRANS_LANGS = { en: 1, es: 1, fr: 1, de: 1, it: 1, pt: 1, ja: 1, ko: 1, zh: 1, ru: 1, nl: 1, pl: 1, ar: 1, hi: 1, tr: 1, sv: 1 }

function trimNum(n) {
    if (!isFinite(n)) return ""
    var s = String(Math.round(n * 1e6) / 1e6)
    return s === "-0" ? "0" : s
}

// Recursive-descent math evaluator: + - * / % ^ (), constants pi/e, functions sqrt/abs/round/floor/ceil/sin/cos/tan/log/ln.
function evaluate(expression) {
    var s = String(expression || "").replace(/\s+/g, "")
    if (!s) return null
    var i = 0
    function unary() {
        if (s[i] === "(") { i++; var v = expr(); if (s[i] !== ")") throw new Error(")"); i++; return v }
        if (s[i] === "-") { i++; return -unary() }
        if (s[i] === "+") { i++; return unary() }
        if (/[a-zA-Z]/.test(s[i] || "")) {
            var idStart = i
            while (i < s.length && /[a-zA-Z]/.test(s[i])) i++
            var fn = s.slice(idStart, i).toLowerCase()
            if (s[i] === "(") {
                i++
                var arg = expr()
                if (s[i] !== ")") throw new Error(")")
                i++
                if (fn === "sqrt") return Math.sqrt(arg)
                if (fn === "abs") return Math.abs(arg)
                if (fn === "round") return Math.round(arg)
                if (fn === "floor") return Math.floor(arg)
                if (fn === "ceil") return Math.ceil(arg)
                if (fn === "sin") return Math.sin(arg)
                if (fn === "cos") return Math.cos(arg)
                if (fn === "tan") return Math.tan(arg)
                if (fn === "log") return Math.log10 ? Math.log10(arg) : Math.log(arg) / Math.LN10
                if (fn === "ln") return Math.log(arg)
                throw new Error("fn")
            }
            if (fn === "pi") return Math.PI
            if (fn === "e") return Math.E
            throw new Error("ident")
        }
        var start = i
        while (i < s.length && /[0-9.]/.test(s[i])) i++
        if (start === i) throw new Error("number")
        var n = Number(s.slice(start, i))
        if (!isFinite(n)) throw new Error("number")
        return n
    }
    function power() {
        var v = unary()
        if (s[i] === "^") { i++; return Math.pow(v, power()) }
        return v
    }
    function term() {
        var v = power()
        while (i < s.length) {
            if (s[i] === "*") { i++; v *= power() }
            else if (s[i] === "/") { i++; var d = power(); if (d === 0) throw new Error("div0"); v /= d }
            else if (s[i] === "%") { i++; var m = power(); if (m === 0) throw new Error("div0"); v %= m }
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

function isAutoCalc(query) {
    var s = String(query || "").trim()
    if (!s || !/\d/.test(s)) return false
    if (!/^[0-9.\s+\-*/%^()a-zA-Z]+$/.test(s)) return false
    if (!/[+\-*/%^]/.test(s) && !/\b(sqrt|abs|round|floor|ceil|sin|cos|tan|log|ln)\s*\(/i.test(s)) return false
    return evaluate(s) !== null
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

// 10 cm in in (the # before it is optional) -> { value: "3.937008", unit: "in" }
function convert(query) {
    var m = String(query || "").match(/^#?\s*(-?(?:\d+(?:\.\d+)?|\.\d+))\s*([a-zA-Z]+)\s*(?:in|to|->)\s*([a-zA-Z]+)\s*$/i)
    if (!m) return null
    var value = Number(m[1])
    var from = m[2].toLowerCase()
    var to = m[3].toLowerCase()
    var tempFrom = from === "c" || from === "f" || from === "k"
    var tempTo = to === "c" || to === "f" || to === "k"
    if (tempFrom || tempTo) {
        if (!tempFrom || !tempTo) return null
        return { value: trimNum(fromC(toC(value, from), to)), unit: to }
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

function parseFileQuery(query) {
    var s = String(query || "").trim()
    if (!s) return null
    if (s[0] === "~" || s[0] === "/") return { mode: "browse", path: s }
    var m = s.match(/^(?:file:|f:\s)(.*)$/i)
    if (m) return { mode: "find", term: m[1].trim() }
    return null
}

function parseTranslateQuery(query) {
    var s = String(query || "").trim()
    var m = s.match(/^(?:tr|translate)(?:\s+(.*))?$/i)
    if (!m) return null
    var rest = String(m[1] || "").trim()
    if (!rest) return { from: "auto", to: "es", text: "" }
    var pair = rest.match(/^([a-z]{2,5}):([a-z]{2,5})(?:\s+(.*))?$/i)
    if (pair) return { from: pair[1].toLowerCase(), to: pair[2].toLowerCase(), text: String(pair[3] || "").trim() }
    var single = rest.match(/^([a-z]{2})\s+([\s\S]+)$/i)
    if (single && TRANS_LANGS[single[1].toLowerCase()]) {
        return { from: "auto", to: single[1].toLowerCase(), text: single[2].trim() }
    }
    return { from: "auto", to: "en", text: rest }
}

function activeMode(query, clipMode) {
    if (clipMode) return "clip"
    var q = String(query || "")
    var s = q.trim()
    if (parseFileQuery(q)) return "files"
    if (parseTranslateQuery(q)) return "trans"
    if (s.charAt(0) === "=" || isAutoCalc(q)) return "calc"
    if (s.charAt(0) === "#" || convert(s)) return "units"
    if (s.charAt(0) === ":") return "emoji"
    return "apps"
}

function rows(query, data) {
    var q = String(query || "")
    var s = q.trim()
    if (s.charAt(0) === "=") {
        var expr = s.slice(1).trim()
        if (!expr) return [{ smart: true, command: true, kind: "INFO", name: "Type an expression", sub: "= 2+2*3  ·  sqrt(144)", value: "" }]
        var v = evaluate(expr)
        if (v === null) return [{ smart: true, command: true, kind: "WARN", name: "Invalid expression", sub: expr, value: "" }]
        return [{ smart: true, command: true, kind: "CALC", name: trimNum(v), sub: "= " + expr, value: trimNum(v) }]
    }
    if (s.charAt(0) === "#") {
        var c = convert(s)
        if (!c) return [{ smart: true, command: true, kind: "WARN", name: "Use # 10 cm in in", sub: "length · mass · data · speed · temp", value: "" }]
        return [{ smart: true, command: true, kind: "UNIT", name: c.value + " " + c.unit, sub: s, value: c.value + " " + c.unit }]
    }
    if (s.charAt(0) === ":") {
        var em = emojiRows(s, data)
        if (em.length) return em
        return [{ smart: true, command: true, kind: "INFO", name: "Type an emoji name", sub: ": wave  ·  : fire", value: "" }]
    }
    var conv = convert(s)
    if (conv) return [{ smart: true, command: true, kind: "UNIT", name: conv.value + " " + conv.unit, sub: s, value: conv.value + " " + conv.unit, autoCalc: true }]
    if (isAutoCalc(q)) {
        var av = evaluate(q)
        if (av !== null) return [{ smart: true, command: true, kind: "CALC", name: trimNum(av), sub: "= " + s, value: trimNum(av), autoCalc: true }]
    }
    return []
}
