.pragma library

// ControlCenterLayout — pure layout normalization, drag-drop card moves, responsive slab sizing,
// Monday-first month calendar grid, and note sorting for the 3-Bay Cockpit Slab.
// Tested by tools/control-center-check.mjs.

var ALL_CARDS = ["profile", "calendar", "media", "notes", "controls", "telemetry"]
var DEFAULT_BAYS = [["profile", "calendar"], ["media", "notes"], ["controls", "telemetry"]]
var QUICK_CONTROLS = ["wifi", "bt", "dnd", "glass", "night", "caffeine", "mic", "power", "vpn", "privacy", "air"]
var QUICK_SLOTS = 6

function defaultQuickControls() { return QUICK_CONTROLS.slice(0, QUICK_SLOTS) }

function normalizeQuickControls(raw) {
    var allowed = Array.isArray(raw) ? raw : []
    return [...new Set(allowed.filter(key => QUICK_CONTROLS.includes(key)).concat(defaultQuickControls()))].slice(0, QUICK_SLOTS)
}
var CARD_META = {
    profile:   { title: "IDENTITY",  short: "PROFILE" },
    calendar:  { title: "SCHEDULE",  short: "CALENDAR" },
    media:     { title: "MEDIA",     short: "MEDIA" },
    notes:     { title: "NOTES",     short: "NOTES" },
    controls:  { title: "CONTROLS",  short: "CONTROLS" },
    telemetry: { title: "TELEMETRY", short: "TELEMETRY" }
}

// Profile card look: avatar / banner size steps, whether the banner spans the whole slab ("wide") and whether it
// carries the fastfetch facts ("fetch").
// sizes are dragged in EDIT LAYOUT (pixels, clamped); the old S/M/L steps still load
var PROFILE_PX = { avatar: { s: 36, m: 52, l: 72 }, banner: { s: 98, m: 140, l: 196 } }
var PROFILE_LIMITS = { avatar: [28, 120], banner: [80, 360] }
var PROFILE_DEFAULT = { avatarPx: 36, bannerPx: 98 }

function clampProfile(kind, px) {
    var lim = PROFILE_LIMITS[kind]
    return Math.round(Math.max(lim[0], Math.min(lim[1], Number(px) || 0)))
}

function normalizeProfile(raw) {
    var p = raw && typeof raw === "object" ? raw : {}
    var av = Number(p.avatarPx) > 0 ? p.avatarPx : (PROFILE_PX.avatar[p.avatar] || PROFILE_DEFAULT.avatarPx)
    var bn = Number(p.bannerPx) > 0 ? p.bannerPx : (PROFILE_PX.banner[p.banner] || PROFILE_DEFAULT.bannerPx)
    return {
        avatarPx: clampProfile("avatar", av),
        bannerPx: clampProfile("banner", bn),
        span: p.span === "wide" ? "wide" : "card",
        fetch: p.fetch !== false
    }
}

function profileMetrics(raw) {
    var p = normalizeProfile(raw)
    // the banner always leaves room for the avatar row (avatar + 16px padding + a little banner above it)
    return { avatarPx: p.avatarPx, bannerPx: Math.max(p.bannerPx, p.avatarPx + 34), wide: p.span === "wide", fetch: p.fetch }
}

// dragging the banner's right edge: far enough out turns it full width, far enough in turns it back into a card
function spanAfterDrag(span, dx) {
    if (span !== "wide" && dx > 40) return "wide"
    if (span === "wide" && dx < -40) return "card"
    return span === "wide" ? "wide" : "card"
}

// A bay as the user sees it: the wide profile lives above the bays, so it drops out of its bay's list.
function visibleCards(list, skip) {
    return (Array.isArray(list) ? list : []).filter(function (id) { return id !== skip })
}

// Map a slot index in the visible list back to the stored list (skip sits in the stored list, hidden).
function realIndex(list, skip, visibleIdx) {
    var src = Array.isArray(list) ? list : []
    if (!skip || src.indexOf(skip) < 0) return visibleIdx
    var vis = visibleCards(src, skip)
    if (visibleIdx >= vis.length) return src.length
    return src.indexOf(vis[Math.max(0, visibleIdx)])
}

function defaultBayOf(cardId) {
    for (var b = 0; b < DEFAULT_BAYS.length; b++) {
        if (DEFAULT_BAYS[b].indexOf(cardId) >= 0) return b
    }
    return 0
}

function normalizeLayout(rawBays, rawHidden) {
    var seen = {}
    var bays = [[], [], []]
    if (Array.isArray(rawBays)) {
        for (var b = 0; b < 3; b++) {
            var src = Array.isArray(rawBays[b]) ? rawBays[b] : []
            for (var i = 0; i < src.length; i++) {
                var id = String(src[i] || "")
                if (ALL_CARDS.indexOf(id) >= 0 && !seen[id]) {
                    bays[b].push(id)
                    seen[id] = true
                }
            }
        }
    }
    var hidden = []
    if (Array.isArray(rawHidden)) {
        for (var h = 0; h < rawHidden.length; h++) {
            var hid = String(rawHidden[h] || "")
            if (ALL_CARDS.indexOf(hid) >= 0 && !seen[hid]) {
                hidden.push(hid)
                seen[hid] = true
            }
        }
    }
    for (var k = 0; k < ALL_CARDS.length; k++) {
        var cid = ALL_CARDS[k]
        if (!seen[cid]) {
            bays[defaultBayOf(cid)].push(cid)
            seen[cid] = true
        }
    }
    return { bays: bays, hidden: hidden }
}

function cloneState(bays, hidden) {
    var norm = normalizeLayout(bays, hidden)
    return {
        bays: [norm.bays[0].slice(), norm.bays[1].slice(), norm.bays[2].slice()],
        hidden: norm.hidden.slice()
    }
}

function moveCard(bays, hidden, cardId, targetBay, targetIndex) {
    if (ALL_CARDS.indexOf(cardId) < 0) return cloneState(bays, hidden)
    var st = cloneState(bays, hidden)
    var tb = Math.max(0, Math.min(2, Math.round(Number(targetBay) || 0)))
    var origBay = -1
    var origIdx = -1
    for (var b = 0; b < 3; b++) {
        var idx = st.bays[b].indexOf(cardId)
        if (idx >= 0) { origBay = b; origIdx = idx; st.bays[b].splice(idx, 1) }
    }
    var hi = st.hidden.indexOf(cardId)
    if (hi >= 0) st.hidden.splice(hi, 1)
    var ti = Number(targetIndex)
    if (!Number.isFinite(ti)) ti = st.bays[tb].length
    if (origBay === tb && origIdx >= 0 && origIdx < ti) ti = ti - 1
    ti = Math.max(0, Math.min(st.bays[tb].length, Math.round(ti)))
    st.bays[tb].splice(ti, 0, cardId)
    return st
}

function moveCardByDelta(bays, hidden, cardId, dBay, dSlot, skip) {
    var st = cloneState(bays, hidden)
    var curBay = -1
    var curIdx = -1
    for (var b = 0; b < 3; b++) {
        var idx = st.bays[b].indexOf(cardId)
        if (idx >= 0) { curBay = b; curIdx = idx; break }
    }
    if (curBay < 0) return st
    var nb = Math.max(0, Math.min(2, curBay + (Number(dBay) || 0)))
    if (nb !== curBay) {
        return moveCard(st.bays, st.hidden, cardId, nb, Math.min(curIdx, st.bays[nb].length))
    }
    var step = Number(dSlot) || 0
    var ni = curIdx + step
    if (skip && step !== 0 && st.bays[curBay][ni] === skip) ni += step   // hop over the hidden wide profile
    ni = Math.max(0, Math.min(st.bays[curBay].length - 1, ni))
    if (ni === curIdx || st.bays[curBay][ni] === skip) return st
    st.bays[curBay].splice(curIdx, 1)
    st.bays[curBay].splice(ni, 0, cardId)
    return st
}

function hideCard(bays, hidden, cardId) {
    if (ALL_CARDS.indexOf(cardId) < 0) return cloneState(bays, hidden)
    var st = cloneState(bays, hidden)
    for (var b = 0; b < 3; b++) {
        var idx = st.bays[b].indexOf(cardId)
        if (idx >= 0) st.bays[b].splice(idx, 1)
    }
    if (st.hidden.indexOf(cardId) < 0) st.hidden.push(cardId)
    return st
}

function showCard(bays, hidden, cardId, targetBay) {
    var tb = targetBay !== undefined ? targetBay : defaultBayOf(cardId)
    return moveCard(bays, hidden, cardId, tb, 99)
}

function findCardBay(bays, cardId) {
    if (!Array.isArray(bays)) return 2
    for (var b = 0; b < 3; b++) {
        if (Array.isArray(bays[b]) && bays[b].indexOf(cardId) >= 0) return b
    }
    return 2
}

function clampSlabWidth(barWidth) {
    var w = Math.max(1, Number(barWidth) || 1)
    var twoCol = w < 920
    var cap = twoCol ? 600 : 820
    return { twoCol: twoCol, panelW: Math.min(cap, Math.max(1, Math.round(w - 24))) }
}

function monthGrid(year, monthIndex, todayDate) {
    var y = Number(year)
    var m = Number(monthIndex)
    var first = new Date(y, m, 1, 12, 0, 0)
    var lead = (first.getDay() + 6) % 7
    var start = new Date(y, m, 1 - lead, 12, 0, 0)
    var ty = todayDate ? todayDate.getFullYear() : -1
    var tm = todayDate ? todayDate.getMonth() : -1
    var td = todayDate ? todayDate.getDate() : -1
    var cells = []
    for (var i = 0; i < 42; i++) {
        var d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i, 12, 0, 0)
        cells.push({
            day: d.getDate(),
            date: d,
            inMonth: d.getMonth() === m && d.getFullYear() === y,
            isToday: d.getFullYear() === ty && d.getMonth() === tm && d.getDate() === td
        })
    }
    return cells
}

function sortNotes(notes) {
    if (!Array.isArray(notes)) return []
    return notes.slice().sort(function (a, b) {
        if (Boolean(a.pinned) !== Boolean(b.pinned)) return a.pinned ? -1 : 1
        return (Number(b.updatedAt) || 0) - (Number(a.updatedAt) || 0)
    })
}
