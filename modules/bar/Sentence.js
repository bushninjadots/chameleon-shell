.pragma library

// Sentence — the bar as one line of plain text (SentenceModule.qml). Pure: takes what the computer is doing, returns the
// words. Each piece is { lead, word, tail, warn }: plain text before, the word that is a button, plain text after.
// A piece with nothing to say is left out, and the full stops and commas follow.

var order = ["time", "weather", "desk", "news", "net", "volume", "battery", "player", "launcher", "bento", "app", "games", "notifications", "settings"]

function cut(s, n) {
    s = String(s || "").replace(/\s+/g, " ").trim()
    return s.length <= n ? s : s.slice(0, Math.max(1, n - 1)).replace(/[\s.,:;-]+$/, "") + "…"
}

// level 0: everything, in full sentences · 1: shorter names and joins · 2: no app, no song
function build(st, level) {
    const out = {}, song = level === 0 ? 26 : 14
    const put = (id, lead, word, tail, warn) => { out[id] = { lead: lead, word: String(word), tail: tail || "", warn: warn === true } }
    put("time", "It's ", st.time)
    if (st.temp && level < 2) put("weather", " and ", st.temp)
    put("desk", level === 0 ? ", on desk " : ", desk ", st.desk, ".")

    if (st.news) { const n = cut(st.news, level === 0 ? 64 : 40); put("news", " ", n, /[.!?…]$/.test(n) ? "" : ".") }
    else {
        const facts = []
        facts.push(st.wired ? ["net", "", "wired in"] : st.online ? ["net", level === 0 ? "you're on " : "", cut(st.ssid || "Wi-Fi", level === 0 ? 22 : 12)] : ["net", "", "[!] offline", true])
        facts.push(st.sound === null ? ["volume", "", "no sound"] : st.muted ? ["volume", "sound is ", "off"] : ["volume", level === 0 ? "sound at " : "sound ", st.sound])
        if (st.battery !== null) facts.push(["battery", (st.low ? "[!] " : "") + (level === 0 ? "battery at " : "battery "), st.battery, st.low])
        if (st.song && level < 2) facts.push(["player", "", cut(st.song, song), false, st.playing ? " is playing" : " is paused"])
        facts.forEach((f, i) => {
            const last = i === facts.length - 1
            let lead = i === 0 ? " " + (f[1] ? f[1].charAt(0).toUpperCase() + f[1].slice(1) : "") : (last ? (facts.length > 2 ? ", and " : " and ") : ", ") + f[1]
            put(f[0], lead, i === 0 && !f[1] ? f[2].charAt(0).toUpperCase() + f[2].slice(1) : f[2], (f[4] || "") + (last ? "." : ""), f[3])
        })
    }

    put("launcher", " ", "Search")
    const acts = [["bento", "controls"]]
    if (st.app && level < 2) acts.push(["app", st.app])
    acts.push(["games", level === 0 ? "a game" : "games"], ["notifications", st.unread > 0 ? st.unread + (st.unread === 1 ? " message" : " messages") : "messages"], ["settings", "settings"])
    acts.forEach((a, i) => put(a[0], i === 0 ? (level === 0 ? ", or open " : " or ") : i === acts.length - 1 ? " or " : ", ", a[1], i === acts.length - 1 ? "." : ""))
    return out
}

function length(parts) { return order.reduce((n, id) => n + (parts[id] ? parts[id].lead.length + parts[id].word.length + parts[id].tail.length : 0), 0) }
// the fullest wording that fits in `chars` letters
function fit(st, chars) {
    let parts = null
    for (let level = 0; level < 3; level++) { parts = build(st, level); if (length(parts) <= chars) return parts }
    return parts
}
function text(parts) { return order.map(id => parts[id] ? parts[id].lead + parts[id].word + parts[id].tail : "").join("") }
