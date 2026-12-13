.pragma library

// KeyNav — unified keyboard navigation decoder across Chameleon overlays.
// Qt key constants are kept explicit so pure Node checks can verify without a QML engine.
var KEY_ESCAPE = 0x01000000
var KEY_TAB = 0x01000001
var KEY_BACKTAB = 0x01000002
var KEY_RETURN = 0x01000004
var KEY_ENTER = 0x01000005
var KEY_UP = 0x01000013
var KEY_DOWN = 0x01000015
var KEY_SLASH = 0x2f
var KEY_1 = 0x31
var KEY_9 = 0x39
var KEY_J = 0x4a
var KEY_K = 0x4b
var KEY_N = 0x4e
var KEY_P = 0x50

var MOD_SHIFT = 0x02000000
var MOD_CTRL = 0x04000000
var MOD_ALT = 0x08000000

function nextIndex(cur, delta, count, wrap) {
    var n = Math.max(0, Math.floor(Number(count) || 0))
    if (n <= 0) return -1
    var c = Math.floor(Number(cur) || 0)
    var d = Math.floor(Number(delta) || 0)
    if (wrap !== false) return ((c + d) % n + n) % n
    return Math.max(0, Math.min(n - 1, c + d))
}

function action(key, modifiers, opts) {
    var o = opts || {}
    var mods = Number(modifiers) || 0
    var ctrl = (mods & MOD_CTRL) !== 0
    var shift = (mods & MOD_SHIFT) !== 0
    var alt = (mods & MOD_ALT) !== 0
    var inText = Boolean(o.inTextInput)
    var none = { kind: "none", delta: 0, index: -1 }

    if (key === KEY_ESCAPE) return { kind: "dismiss", delta: 0, index: -1 }

    if (key === KEY_UP || (ctrl && key === KEY_P) || (!inText && !ctrl && !alt && key === KEY_K))
        return { kind: "move", delta: -1, index: -1 }

    if (key === KEY_DOWN || (ctrl && key === KEY_N) || (!inText && !ctrl && !alt && key === KEY_J))
        return { kind: "move", delta: 1, index: -1 }

    if ((ctrl && (key === KEY_TAB || key === KEY_BACKTAB)) || (o.tabSwitches && !ctrl && (key === KEY_TAB || key === KEY_BACKTAB)))
        return { kind: "tab", delta: (key === KEY_BACKTAB || shift) ? -1 : 1, index: -1 }

    if (key === KEY_RETURN || key === KEY_ENTER)
        return { kind: (o.shiftSecondary && (shift || ctrl)) ? "secondary" : "accept", delta: 0, index: -1 }

    if ((ctrl && key === KEY_K) || (!inText && !ctrl && !alt && key === KEY_SLASH))
        return { kind: "search", delta: 0, index: -1 }

    if ((!inText && !ctrl) || alt) {
        if (key >= KEY_1 && key <= KEY_9) return { kind: "number", delta: 0, index: key - KEY_1 }
    }

    return none
}
