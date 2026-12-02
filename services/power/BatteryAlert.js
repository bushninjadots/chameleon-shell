.pragma library

// BatteryAlert — when to warn about a draining battery (services/BatteryWatch.qml). Pure; checked by
// tools/stats-check.mjs. `sent` is the lowest level already announced during this discharge (100 = none).
var LEVELS = [10, 20]          // most urgent first: crossing both at once announces only 10 %

// -> { fire: 0 | 10 | 20, sent }
function next(pct, discharging, sent) {
    var s = Number(sent) || 100
    if (!discharging || !(pct >= 0)) return { fire: 0, sent: 100 }      // charging / AC re-arms both levels
    var p = pct > 1 ? pct : pct * 100
    for (var i = 0; i < LEVELS.length; i++) {
        var lvl = LEVELS[i]
        if (p <= lvl && s > lvl) return { fire: lvl, sent: lvl }
    }
    return { fire: 0, sent: s }
}
