.pragma library

// InputParse — pure keymap name -> short layout code & Hyprland keyboard/sysfs LED parsers.

var LAYOUT_MAP = {
    "english (uk)": "UK",
    "english (us)": "US",
    "english (intl.)": "US",
    "spanish": "ES",
    "french": "FR",
    "german": "DE",
    "italian": "IT",
    "portuguese": "PT",
    "russian": "RU",
    "japanese": "JP",
    "korean": "KR",
    "chinese": "ZH",
    "polish": "PL",
    "dutch": "NL",
    "swedish": "SE",
    "norwegian": "NO",
    "danish": "DK",
    "finnish": "FI",
    "czech": "CZ",
    "turkish": "TR",
    "arabic": "AR",
    "hebrew": "HE",
    "ukrainian": "UA"
}

function shortLayout(name) {
    var raw = String(name || "").trim()
    if (!raw) return "US"
    var low = raw.toLowerCase()
    if (LAYOUT_MAP[low]) return LAYOUT_MAP[low]
    for (var k in LAYOUT_MAP) {
        if (low.indexOf(k) === 0) return LAYOUT_MAP[k]
    }
    var paren = raw.match(/\(([A-Za-z]{2,3})\)/)
    if (paren) return paren[1].toUpperCase()
    var clean = raw.replace(/[^A-Za-z]/g, "").toUpperCase()
    return clean.slice(0, 2) || "KB"
}

function parseMainKeyboard(jsonText) {
    var empty = { name: "", keymap: "", code: "US", capsLock: false, numLock: false }
    if (!jsonText) return empty
    try {
        var obj = typeof jsonText === "string" ? JSON.parse(jsonText) : jsonText
        var kbs = obj && Array.isArray(obj.keyboards) ? obj.keyboards : []
        if (!kbs.length) return empty
        var kb = kbs.find(function (k) { return k && k.main }) || kbs[0]
        var km = String(kb.active_keymap || "")
        return {
            name: String(kb.name || ""),
            keymap: km,
            code: shortLayout(km),
            capsLock: Boolean(kb.capsLock),
            numLock: Boolean(kb.numLock)
        }
    } catch (e) {
        return empty
    }
}

function parseLedLines(text) {
    var out = { kbdPath: "", kbdVal: 0, kbdMax: 1, capsPath: "", capsVal: 0, numPath: "", numVal: 0 }
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
        var cols = lines[i].trim().split("\t")
        if (cols.length < 3) continue
        var kind = cols[0], dir = cols[1], val = parseInt(cols[2], 10) || 0, mx = parseInt(cols[3], 10) || 1
        if (kind === "kbd") { out.kbdPath = dir; out.kbdVal = val; out.kbdMax = Math.max(1, mx) }
        else if (kind === "caps") { out.capsPath = dir; out.capsVal = val }
        else if (kind === "num") { out.numPath = dir; out.numVal = val }
    }
    return out
}
