.pragma library

// CalcLogic — the launcher's `=` mode: a safe recursive-descent calculator (no eval, no Function) and unit
// conversions. evaluate(rawTerm) → { ok: true, value, formatted, detail } | { ok: false, error } | null (empty).
//   math:  + - * / % ^ ( ) , unary -, pi, e, sqrt abs round floor ceil sin cos tan log (base 10) ln, 0xff, 0b1010
//   units: "<num> [<unit>] to|in <unit>": px↔rem (16 px), c↔f↔k, km mi m ft cm in, kg lb g oz,
//          tb gb mb kb (1024-based), deg↔rad, and radix: dec hex bin oct ("255 to hex", "0xff to dec")

var MAX_LEN = 200, MAX_DEPTH = 64

var FUNCS = {
    sqrt: Math.sqrt, abs: Math.abs, floor: Math.floor, ceil: Math.ceil,
    sin: Math.sin, cos: Math.cos, tan: Math.tan, ln: Math.log,
    log: function (x) { return Math.log(x) / Math.LN10 },
    round: function (x, d) { var f = Math.pow(10, d || 0); return Math.round(x * f) / f }
}
var CONSTS = { pi: Math.PI, e: Math.E }

function tokenize(s) {
    var out = [], i = 0
    while (i < s.length) {
        var c = s[i]
        if (/\s/.test(c)) { i++; continue }
        var m = /^(0x[0-9a-f]+|0b[01]+|(?:\d+\.?\d*|\.\d+)(?:e[+-]?\d+)?)/i.exec(s.slice(i))
        if (m) {
            var t = m[1].toLowerCase()
            var v = t.indexOf("0x") === 0 ? parseInt(t.slice(2), 16) : t.indexOf("0b") === 0 ? parseInt(t.slice(2), 2) : parseFloat(t)
            out.push({ t: "num", v: v }); i += m[1].length; continue
        }
        m = /^[a-z_]+/i.exec(s.slice(i))
        if (m) { out.push({ t: "id", v: m[0].toLowerCase() }); i += m[0].length; continue }
        if ("+-*/%^(),".indexOf(c) >= 0) { out.push({ t: c }); i++; continue }
        if (c === "×") { out.push({ t: "*" }); i++; continue }
        if (c === "÷") { out.push({ t: "/" }); i++; continue }
        throw new Error("unexpected '" + c + "'")
    }
    return out
}

function parse(tokens) {
    var pos = 0, depth = 0
    function peek() { return tokens[pos] ? tokens[pos].t : "" }
    function eat(t) { if (peek() !== t) throw new Error(t ? "expected '" + t + "'" : "unexpected end"); return tokens[pos++] }
    function guard() { if (++depth > MAX_DEPTH) throw new Error("too deeply nested") }
    function expr() {
        guard()
        var v = term()
        while (peek() === "+" || peek() === "-") v = tokens[pos++].t === "+" ? v + term() : v - term()
        depth--
        return v
    }
    function term() {
        var v = unary()
        while (peek() === "*" || peek() === "/" || peek() === "%") {
            var op = tokens[pos++].t, r = unary()
            v = op === "*" ? v * r : op === "/" ? v / r : v % r
        }
        return v
    }
    function unary() {
        if (peek() === "-") { pos++; guard(); var n = -unary(); depth--; return n }
        if (peek() === "+") { pos++; guard(); var p = unary(); depth--; return p }
        return power()
    }
    function power() {
        var base = primary()
        if (peek() === "^") { pos++; guard(); var ex = unary(); depth--; return Math.pow(base, ex) }
        return base
    }
    function primary() {
        var tk = tokens[pos]
        if (!tk) throw new Error("unexpected end")
        if (tk.t === "num") { pos++; return tk.v }
        if (tk.t === "(") { pos++; var v = expr(); eat(")"); return v }
        if (tk.t === "id") {
            pos++
            if (FUNCS.hasOwnProperty(tk.v)) {
                eat("(")
                var args = [expr()]
                while (peek() === ",") { pos++; args.push(expr()) }
                eat(")")
                return FUNCS[tk.v].apply(null, args)
            }
            if (CONSTS.hasOwnProperty(tk.v)) return CONSTS[tk.v]
            throw new Error("unknown name '" + tk.v + "'")
        }
        throw new Error("unexpected '" + tk.t + "'")
    }
    var result = expr()
    if (pos < tokens.length) throw new Error("unexpected '" + tokens[pos].t + "'")
    return result
}

// 12 significant digits, no float noise: 0.1+0.2 → "0.3"
function fmt(n, digits) {
    if (!isFinite(n)) return String(n)
    var r = Number(n.toPrecision(digits || 12))
    return Math.abs(r) >= 1e15 || (r !== 0 && Math.abs(r) < 1e-9) ? r.toExponential(6).replace(/\.?0+e/, "e") : String(r)
}

// unit → [family, factor to the family's base] (temperature and radix are special-cased)
var UNITS = {
    px: ["css", 1], rem: ["css", 16],
    m: ["len", 1], km: ["len", 1000], cm: ["len", 0.01], mm: ["len", 0.001], mi: ["len", 1609.344], ft: ["len", 0.3048], "in": ["len", 0.0254],
    kg: ["mass", 1], g: ["mass", 0.001], lb: ["mass", 0.45359237], oz: ["mass", 0.028349523125],
    kb: ["data", 1], mb: ["data", 1024], gb: ["data", 1048576], tb: ["data", 1073741824],
    deg: ["angle", Math.PI / 180], rad: ["angle", 1],
    c: ["temp", 0], f: ["temp", 0], k: ["temp", 0],
    dec: ["radix", 10], hex: ["radix", 16], bin: ["radix", 2], oct: ["radix", 8]
}
var ALIAS = {
    meter: "m", meters: "m", metre: "m", metres: "m", kilometer: "km", kilometers: "km", mile: "mi", miles: "mi",
    feet: "ft", foot: "ft", inch: "in", inches: "in", centimeter: "cm", centimeters: "cm", lbs: "lb", pound: "lb", pounds: "lb",
    kilo: "kg", kilos: "kg", gram: "g", grams: "g", degree: "deg", degrees: "deg", "°": "deg", radian: "rad", radians: "rad",
    celsius: "c", "°c": "c", fahrenheit: "f", "°f": "f", kelvin: "k", decimal: "dec", binary: "bin", octal: "oct", hexadecimal: "hex"
}
function unitOf(u) { var k = String(u || "").toLowerCase(); k = ALIAS[k] || k; return UNITS.hasOwnProperty(k) ? k : "" }

function toC(v, u) { return u === "f" ? (v - 32) * 5 / 9 : u === "k" ? v - 273.15 : v }
function fromC(c, u) { return u === "f" ? c * 9 / 5 + 32 : u === "k" ? c + 273.15 : c }

function convert(term) {
    var m = /^(-?(?:0x[0-9a-f]+|0b[01]+|\d+\.?\d*|\.\d+))\s*([a-z°]+)?\s+(?:to|in)\s+([a-z°]+)$/i.exec(term)
    if (!m) return null
    var lit = m[1].toLowerCase(), neg = lit.charAt(0) === "-", body = neg ? lit.slice(1) : lit
    var radixIn = body.indexOf("0x") === 0 ? "hex" : body.indexOf("0b") === 0 ? "bin" : ""
    var value = radixIn === "hex" ? parseInt(body.slice(2), 16) : radixIn === "bin" ? parseInt(body.slice(2), 2) : parseFloat(body)
    if (neg) value = -value
    var to = unitOf(m[3]), from = m[2] ? unitOf(m[2]) : (UNITS[to] && UNITS[to][0] === "radix" ? (radixIn || "dec") : "")
    if (!from || !to) return { ok: false, error: "unknown unit" }
    var ff = UNITS[from][0], tf = UNITS[to][0]
    if (ff !== tf) return { ok: false, error: "can't convert " + from + " to " + to }
    var label = fmt(value) + " " + from.toUpperCase() + " → " + to.toUpperCase()
    if (ff === "radix") {
        if (Math.floor(value) !== value) return { ok: false, error: "radix needs a whole number" }
        var base = UNITS[to][1], s = Math.abs(value).toString(base)
        var pre = to === "hex" ? "0x" : to === "bin" ? "0b" : to === "oct" ? "0o" : ""
        return { ok: true, value: value, formatted: (value < 0 ? "-" : "") + pre + s, detail: label }
    }
    var out = ff === "temp" ? fromC(toC(value, from), to) : value * UNITS[from][1] / UNITS[to][1]
    if (!isFinite(out)) return { ok: false, error: "out of range" }
    var unit = to === "c" || to === "f" ? "°" + to.toUpperCase() : to === "k" ? "K" : to
    return { ok: true, value: out, formatted: fmt(out, 6) + (ff === "css" ? "" : " ") + unit,
             detail: label + (ff === "data" ? " (1024-BASED)" : ff === "css" ? " (16PX ROOT)" : "") }
}

function evaluate(rawTerm) {
    var term = String(rawTerm || "").trim()
    if (!term) return null
    if (term.length > MAX_LEN) return { ok: false, error: "too long" }
    var conv = convert(term)
    if (conv) return conv
    try {
        var v = parse(tokenize(term))
        if (typeof v !== "number" || !isFinite(v)) return { ok: false, error: v !== v ? "not a number" : "infinite" }
        return { ok: true, value: v, formatted: fmt(v), detail: "= " + term }
    } catch (e) {
        return { ok: false, error: String(e && e.message || e) }
    }
}
