.pragma library

// Playhead — where a song really is. Quickshell asks a player for its position when the song or its state changes and counts
// on by itself from there; an answer that was late, a song that starts over or a player that stalled leaves it off until the
// next change. PositionProbe asks again and keeps the difference here. Pure; checked by tools/lyrics-check.mjs.

var SAME = 60     // ms two counts may differ and still be the same one

// The difference between a reading { pos: seconds, at: epoch ms } and what Quickshell counts at `now` (`counted`, seconds).
// `base` tells later whether Quickshell still counts from the same start.
function measure(reading, counted, now, rate, playing) {
    var r = playing ? (Number(rate) || 1) : 0
    return { drift: reading.pos + (now - reading.at) / 1000 * r - counted, base: counted * 1000 - now * r, rate: r }
}

// is `fix` still about the count that says `counted` at `now`?
function holds(fix, counted, now, rate, playing) {
    if (!fix) return false
    var r = playing ? (Number(rate) || 1) : 0
    return r === fix.rate && Math.abs(counted * 1000 - now * r - fix.base) <= SAME
}

function corrected(fix, counted, now, rate, playing) {
    return Math.max(0, holds(fix, counted, now, rate, playing) ? counted + fix.drift : counted)
}

// ms until the player is asked again: now and then while it plays, and right after the song should have ended (it may repeat)
function nextAsk(every, pos, length, rate) {
    var left = length > 0 ? (length - pos) / (Number(rate) || 1) * 1000 + 400 : Infinity
    return Math.round(Math.max(400, left > 0 ? Math.min(every, left) : every))
}
