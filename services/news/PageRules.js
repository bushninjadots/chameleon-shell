.pragma library

// PageRules — what stands on the Front page widget (services/NewsPage.qml, modules/widgets/PaperWidget.qml): which stories, in
// which order, what their headlines say and what Cham does beside one without a picture. Pure: tools/front-page-check.mjs.

var MOST = 8
var OWN = ["fact", "music", "site"]        // told by the shell itself: the headline only says "Did you know", the news is in the text

function headline(item) {
    var t = String(OWN.indexOf(item.kind) >= 0 && item.text || item.title || "").trim()
    if (OWN.indexOf(item.kind) < 0) return t              // "gcc 17 is out" is written like that
    t = t.replace(/^that\s+/, "").replace(/\?$/, "")
    return t.charAt(0).toUpperCase() + t.slice(1)
}
// the words under the picture while nobody talks
function more(item) { return OWN.indexOf(item.kind) >= 0 ? "" : String(item.text || "").trim() }

// newest first, no story twice, and no source with more than three while others have something to say
function stories(latest, extras, updates) {
    var all = (extras || []).concat(latest || []).filter(function (i) { return i && i.id && headline(i) }), seen = {}, count = {}, first = [], rest = []
    all.sort(function (a, b) { return (b.at || 0) - (a.at || 0) })
    if (updates && updates.id) all.splice(Math.min(2, all.length), 0, updates)      // it has no time of its own: near the top, never the lead
    all.forEach(function (i) {
        var h = headline(i).toLowerCase(), from = i.from || i.kind
        if (seen[i.id] || seen["=" + h]) return
        seen[i.id] = seen["=" + h] = true
        count[from] = (count[from] || 0) + 1;
        (count[from] <= 3 ? first : rest).push(i)
    })
    return first.concat(rest).slice(0, MOST)
}

// the page is a row of ids. What is new comes on top, the rest keeps the order it had; the first list is taken as it is
function merged(order, list) {
    var ids = list.map(function (i) { return i.id })
    var fresh = ids.filter(function (i) { return order.indexOf(i) < 0 })
    return fresh.concat(order.filter(function (i) { return ids.indexOf(i) >= 0 }))
}
// a picked one goes to the top and the others keep their order
function lifted(order, id) { return order.indexOf(id) < 0 ? order : [id].concat(order.filter(function (i) { return i !== id })) }
// the page turns by itself: the next one leads, the last lead goes to the end
function turned(order) { return order.slice(1).concat(order.slice(0, 1)) }

function ago(at, now) {
    var s = Math.max(0, now - at)
    return !at ? "" : s < 5400 ? Math.max(1, Math.round(s / 60)) + " min" : s < 129600 ? Math.round(s / 3600) + " h" : Math.round(s / 86400) + " d"
}

// what Cham does beside a story without a picture
var SCENES = { updates: "tools", music: "music", podcast: "music", game: "game", youtube: "film", project: "code", fact: "idea", site: "idea", social: "talk", group: "talk" }
function scene(item) { return item ? SCENES[item.kind] || "paper" : "sleep" }
// the same story always finds him in the same mood, the next one in another
function mood(item) {
    var s = String(item ? item.id : ""), h = 7
    for (var i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 9973
    return h
}
