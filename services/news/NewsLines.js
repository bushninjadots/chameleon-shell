.pragma library

// NewsLines — what the spoken news says and when it keeps quiet (services/NewsService.qml). Pure: tools/news-check.mjs.

var KINDS = ["news", "youtube", "podcast", "social", "game", "project", "topic", "group"]      // what a source can be; "music" is only told
// id: whose voice it is; manner: from whom it borrows some of its ups and downs (0..1 of them), because on its own it is flatter; blend: a second voice in the sound
var VOICES = [ { v: "max", id: "am_puck", manner: ["am_fenrir", 0.5], speed: 1.06, t: "MAX" }, { v: "vera", id: "af_heart", speed: 1.02, t: "VERA" },
    { v: "george", id: "bm_george", manner: ["bm_fable", 0.6], speed: 1.05, t: "GEORGE" }, { v: "isabella", id: "bf_isabella", manner: ["bf_alice", 0.7], speed: 1.05, t: "ISABELLA" },
    { v: "dad", id: "am_echo", blend: ["am_onyx", 0.45], speed: 0.95, t: "DAD" } ]
var VOLUMES = { quiet: 0.35, normal: 0.65, loud: 1 }
var MOST_NOTES = 6, MOST_SPOKEN = 3      // of one look at the sources: a busy morning is not read out for ten minutes

function voice(v) { for (var i = 0; i < VOICES.length; i++) if (VOICES[i].v === v) return VOICES[i]; return VOICES[0] }

// what a sentence sounds like: no links, signs or emoji, and no shouting
function spoken(s) {
    return String(s || "").replace(/https?:\S+/g, "").replace(/(^|\s)@(?=\w)/g, "$1").replace(/[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]/gu, "")
        .replace(/&/g, " and ").replace(/\+\+/g, " plus plus").replace(/\betc\.(?=\s+[a-z])/g, "and so on").replace(/[|•·–—]+/g, ", ").replace(/≥\s*/g, "at least ").replace(/≤\s*/g, "at most ").replace(/[#*_~^`<>\[\]{}]/g, " ")
        .replace(/\b[A-Z]{5,}\b/g, function (w) { return w.charAt(0) + w.slice(1).toLowerCase() })
        .replace(/\s+([,.!?])/g, "$1").replace(/,(\s*,)+/g, ",").replace(/\s+/g, " ").trim()
}
function ended(s) { return !s || /[.!?…]["”']?$/.test(s) ? s : s + "." }

// how people say it: "do not" is for signs. Somebody's own words stay as they are
var SHORT = [[/\b(do|does|did|is|are|was|were|has|have|had|would|could|should) not\b/gi, "$1n't"], [/\bcannot\b/g, "can't"], [/\bwill not\b/g, "won't"],
    [/(^|[.!?,;:] )(it|that|there|he|she|what) is (?=[a-z])/gi, "$1$2's "], [/\b(they|we|you) are (?=[a-z])/gi, "$1're "], [/\b(they|we|you|it) will (?=[a-z])/gi, "$1'll "], [/\bI am (?=[a-z])/g, "I'm "]]
function human(s) {
    if (/["“”]/.test(s)) return s
    for (var i = 0; i < SHORT.length; i++) s = s.replace(SHORT[i][0], SHORT[i][1])
    return s
}

// names the voice trips over, as they sound
function sounded(s) { return s.replace(/\bHypr(?=land\b)/gi, "Hyper") }

// nobody says "okay, wow" after these
var GRAVE = /\b(dead|dies|died|death|deaths|kill|kills|killed|killing|murder|war|attack|attacks|shooting|shot|bomb\w*|crash|victims?|missing|earthquake|flood\w*|fire|wildfire|cancer|suicide|abuse|assault|rape|hostages?|funeral|tribute|rip|obituary|tragedy|tragic|disaster|famine|genocide|terror\w*|arrested|jailed|layoffs?|laid off)\b/i
var OPEN = {
    news: ["So, this one's from {s}.", "This just in, from {s}.", "Okay, {s} has something.", "Here's one from {s}."],
    youtube: ["Oh, there's a new video from {s}.", "{s} just put out a new video.", "Okay, new on YouTube, from {s}."],
    podcast: ["Oh good, a new episode of {s}.", "There's a new {s}.", "Okay, {s} is back, with a new episode."],
    social: ["{s} just posted.", "Here's {s}.", "Okay, {s} says."],
    game: ["{s} just got an update.", "Okay, there's something new in {s}.", "So, {s} has an update."],
    project: ["{s} has a new version.", "New release from {s}.", "Okay, {s} just shipped something."],
    music: ["You're listening to {s}. Did you know?", "Quick one about {s}.", "Okay, {s}. Here's a thing."],
    topic: ["Something new about {s}.", "Okay, {s}, in the news.", "On {s}, this just came in."],
    group: ["New in the {s} group.", "Somebody in {s} posted this.", "Okay, over in {s}."],
    site: ["So, you're on {s}.", "About {s}, while you're there.", "Okay, {s}. Here's its story."],
    fact: ["Random fact.", "Okay, here's one for you.", "Something you didn't ask for."] }
var PLAIN = { news: "{s}.", youtube: "New video from {s}.", podcast: "New episode of {s}.", social: "{s} posted.", game: "Update for {s}.", project: "New version of {s}.", music: "About {s}.", topic: "On {s}.", group: "New in {s}.", site: "About {s}.", fact: "" }
var REACT = ["Okay. Wow.", "Well, there you go.", "Huh. How about that.", "Okay, I'm interested.", "Right. That's happening."]
// what each of them thinks of it. The dad is nobody in particular: he would rather be on the couch, and he means well
var REACTS = {
    max: REACT.concat(["Oh, I like that one.", "Come on, that's pretty good."]),
    vera: ["Oh, that's nice.", "Huh. I didn't know that.", "I like that.", "Well, good for them.", "Okay, that made me smile."],
    george: ["Well. Rather good, that.", "Hm. Make of that what you will.", "I must say, I'm impressed.", "Right then.", "Well, fancy that."],
    isabella: ["Right, moving on.", "Honestly? Not bad.", "Well, that's one way to do it.", "Hm. I'll take it.", "Lovely."],
    dad: ["Huh. I was about to say that.", "I don't know what that means, but good for them.", "Boy, that sounds like a lot of work.", "Heh. I like it.", "Well, that's enough thinking for me.", "I should tell somebody about that. Maybe after a nap.", "Now I'm hungry."] }
var DADS = {
    news: ["Okay, okay, I'm up. This is from {s}.", "Hey, listen to this one. It's from {s}.", "So I was resting my eyes, and {s} had something."],
    youtube: ["Hey, {s} made a new video.", "Oh boy, a new one from {s}. Move over."],
    podcast: ["Hey, there's a new {s}. Perfect for the couch."],
    social: ["{s} wrote something. Let me find my glasses.", "Hey, {s} says."],
    game: ["Hey, they fixed up {s}.", "{s} got an update. Now it can beat me faster."],
    project: ["Hey, there's a new {s}. Shiny."],
    music: ["Hey, I know this band. {s}.", "Turn it up, it's {s}."],
    topic: ["Hey, here's something about {s}."],
    group: ["Somebody over in {s} says this.", "The folks in {s} are at it again."],
    site: ["So you're on {s}, huh."],
    fact: ["Okay, I read this on a cereal box.", "Here's one to tell at dinner."] }
var AFTER = { news: "", youtube: "It's in your notifications if you want to watch it.", podcast: "Press play when you're ready.", social: "", game: "", project: "", music: "", topic: "", group: "", site: "", fact: "" }

// one item as it is read out. `turn` picks the words, so the same item always sounds the same and the next one does not
function line(item, style, turn, who) {
    var kind = OPEN[item.kind] ? item.kind : "news", n = Math.abs(Math.floor(turn || 0))
    var open = (who === "dad" && DADS[kind]) || OPEN[kind], reacts = REACTS[who] || REACT
    var host = style === "host", from = spoken(item.source) || "one of your sources"
    var out = (host ? open[n % open.length] : PLAIN[kind]).replace("{s}", function () { return from })
    if (kind === "fact") return human((out + " Did you know " + spoken(item.text)).trim())
    if (kind !== "music" && kind !== "site") out += " " + ended(spoken(item.title))
    var more = spoken(item.text)
    var all = item.list || []
    if (all.length > 1 && (kind === "game" || kind === "project")) {      // what changed: the first few, and how many more there are
        out += " What changed: " + all.slice(0, 4).map(function (c) { return ended(spoken(c)) }).join(" ")
        if (all.length > 4) out += " And " + (all.length - 4) + (all.length >= 40 ? " or more" : "") + " more."
    } else if (more) out += " " + ended(more)
    if (host && !GRAVE.test(item.title + " " + item.text)) {
        if (n % 2 === 0) out += " " + reacts[(n / 2) % reacts.length]
        if (AFTER[kind] && n % 3 === 0) out += " " + AFTER[kind]
    }
    return human(out.replace(/\s+/g, " ").trim())
}

// ── the first word of the day ── now: a Date; weather: "" or "12 degrees and light rain"
var DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
var MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
var FIRST = ["Let's see what's new.", "I'll tell you when something comes in.", "Go on, I'll keep an eye on things."]
function hello(now, weather) {
    var h = now.getHours(), hi = h < 5 ? "Still up?" : h < 12 ? "Good morning." : h < 18 ? "Good afternoon." : "Good evening."
    var day = DAYS[now.getDay()] + " " + now.getDate() + " " + MONTHS[now.getMonth()]
    return { kind: "hello", from: "hello", source: "Spoken news", title: hi.replace(/\.$/, ""), text: day + (weather ? ", " + weather : "") + ".", url: "", audio: "",
        say: hi + " It's " + day + (weather ? ", " + weather + " outside" : "") + ". " + FIRST[now.getDate() % FIRST.length] }
}

// ── system updates ──
// the packages worth a word, in this order: what it is called aloud, and whether it only works after a restart
var BIG = [ [/^linux(-(lts|zen|hardened|rt|cachyos\S*))?$/, "the kernel", true], [/^(nvidia(-(open|lts|dkms|open-dkms|utils))?|mesa|vulkan-(radeon|intel|nouveau))(-git)?$/, "the graphics driver", true],
    [/^(systemd|glibc)$/, "the core system", true], [/^hyprland(-git)?$/, "Hyprland", true], [/^quickshell(-git)?$/, "Quickshell", false], [/^pipewire$/, "the sound system", false],
    [/^firefox$/, "Firefox", false], [/^chromium$/, "Chromium", false], [/^google-chrome$/, "Chrome", false], [/^brave-bin$/, "Brave", false], [/^zen-browser(-bin)?$/, "Zen Browser", false],
    [/^steam$/, "Steam", false], [/^discord$/, "Discord", false], [/^spotify(-launcher)?$/, "Spotify", false], [/^(code|visual-studio-code-bin)$/, "VS Code", false] ]
function listed(a) { return a.length < 2 ? a.join("") : a.slice(0, -1).join(", ") + " and " + a[a.length - 1] }
function major(v) { var m = /^(?:\d+:)?(\d+)/.exec(v || ""); return m ? Number(m[1]) : -1 }

// what is waiting, as one item: list = "name old -> new" lines, aur = how many are from the AUR. null = nothing
function updates(list, total, aur) {
    if (!(total > 0)) return null
    var names = [], restart = false, l = (list || []).map(function (s) { return String(s).trim().split(/\s+/) })
    for (var i = 0; i < BIG.length; i++) {
        var hit = l.filter(function (p) { return BIG[i][0].test(p[0]) })[0]
        if (!hit) continue
        var to = major(hit[3]), own = BIG[i][1].charAt(0) !== "t"        // an app that jumps a whole version says to which
        names.push(BIG[i][1] + (own && to > major(hit[1]) && major(hit[1]) > 0 ? " " + to : ""))
        restart = restart || BIG[i][2]
    }
    var few = names.slice(0, 5), one = total === 1, rest = total - aur
    var from = !aur ? "" : !rest ? (one ? ", from the AUR" : ", all from the AUR") : ", " + aur + " of them from the AUR"
    var say = "There " + (one ? "is one system update" : "are " + total + " system updates") + " waiting" + from + ". "
    say += few.length ? (one ? "It's " : few.length === 1 ? "The big one is " : "The big ones are ") + listed(few) + "." : one ? "It's a small one." : "Nothing big among them."
    say += restart ? " You'll need to restart the computer afterwards." : ""
    var text = (few.length ? listed(few).replace(/\bthe /g, "").replace(/^./, function (c) { return c.toUpperCase() }) : one ? String((l[0] || [""])[0]) : "Nothing big") + "."
    return { kind: "updates", from: "updates", source: "System updates", title: one ? "1 update waiting" : total + " updates waiting",
        text: text + (aur ? " " + aur + " from the AUR." : "") + (restart ? " Needs a restart afterwards." : ""), url: "", audio: "", say: say }
}

// what stands in the notification: the whole list of changes, as far as it fits
function body(item) {
    var all = item.list || []
    if (all.length < 2 || item.kind !== "game" && item.kind !== "project") return item.text
    return all.slice(0, 12).map(function (c) { return "• " + c }).join("\n") + (all.length > 12 ? "\n" + "+ " + (all.length - 12) : "")
}
// the Steam games on this computer as sources, the last played first. A program somebody added to Steam has a number of its own, not Steam's
function games(list) {
    return (list || []).filter(function (g) { return /^steam:\d+$/.test(g.id) && Number(g.id.slice(6)) < 2147483648 && g.installed !== false })
        .sort(function (a, b) { return (b.last || 0) - (a.last || 0) }).slice(0, 12)
        .map(function (g) { return { kind: "game", url: "https://store.steampowered.com/feeds/news/app/" + g.id.slice(6) + "/?l=english", name: String(g.name || g.title || "").slice(0, 60) } })
}

// what cuts into the radio: news from the sources and system updates, three at most, short enough for its socket
function flash(fresh) {
    var cut = function (s, n) { return String(s || "").slice(0, n) }
    return pick(fresh.filter(function (i) { return i.kind === "updates" || KINDS.indexOf(i.kind) >= 0 }), null, 3).show.map(function (i) {
        return { id: cut(i.id, 80), kind: i.kind, source: cut(i.source, 60), title: cut(i.title, 300), text: cut(i.text, 400), list: (i.list || []).slice(0, 12).map(function (l) { return cut(l, 200) }), say: cut(i.say, 600) }
    })
}

// ── catch me up ── everything that was not heard, as one show: the first ones told, the others by their title, and how many are left.
// [{ say, ids }]: ids are what has been heard once that line is over. About two minutes, and never more than the 12 lines the voice takes
var SPEED = 2.7                     // words a second
var LEAD = ["First up.", "Next.", "Then this.", "Also.", "Moving on.", "And this one.", "Okay, next."]
var ORDER = { updates: 0, game: 1, project: 2, news: 3, topic: 4, group: 5, social: 6, youtube: 7, podcast: 8 }
function lasts(s) { return s.split(/\s+/).length / SPEED + 0.5 }
function roundup(items, turn, who) {
    var reacts = REACTS[who] || REACT
    var n = Math.abs(Math.floor(turn || 0)), all = pick(items, null, 60).show, count = all.length
    if (!count) return [{ say: "You're all caught up. Nothing new since last time.", ids: [] }]
    var told = all.slice(0, 7).sort(function (a, b) { return ORDER[a.kind] - ORDER[b.kind] }), rest = all.slice(7), out = [], time = 6
    var full = []
    for (var i = 0; i < told.length; i++) {
        var said = told[i].say || line(told[i], "plain", 0), t = lasts(said) + 2
        if (i && time + t > 95) { rest.unshift(told[i]); continue }
        time += t
        var grave = GRAVE.test(told[i].title + " " + told[i].text)
        full.push({ say: (count === 1 ? "" : full.length ? LEAD[1 + (n + i) % (LEAD.length - 1)] + " " : LEAD[0] + " ") + said + (grave || (n + i) % 3 ? "" : " " + reacts[(n + i) % reacts.length]), ids: [told[i].id || ""], title: told[i].title, source: told[i].source, url: told[i].url })
    }
    out.push({ say: count === 1 ? "You missed one thing." : "Here's what you missed. " + count + " things.", ids: [] })
    out = out.concat(full)
    var quick = [], ids = []
    for (var j = 0; j < rest.length && quick.length < 6; j++) {
        var s = (spoken(rest[j].source) || "Somebody") + ": " + ended(spoken(rest[j].title))
        if (time + lasts(s) > 118) break
        time += lasts(s); quick.push(s); ids.push(rest[j].id || "")
    }
    if (quick.length) out.push({ say: "And quickly. " + quick.join(" "), ids: ids })
    var left = rest.length - quick.length
    if (left > 0) out.push({ say: "There " + (left === 1 ? "is one more" : "are " + left + " more") + " in your notifications.", ids: rest.slice(quick.length).map(function (r) { return r.id || "" }) })
    out.push({ say: count === 1 ? "And that's it." : "And that's it. You're all caught up.", ids: [] })
    return out
}

// what of a batch is shown and what is read. Every source gets its turn before one gets a second
function pick(fresh, silent, most) {
    var by = {}, order = [], out = []
    for (var i = 0; i < fresh.length; i++) { var k = fresh[i].from; if (!by[k]) { by[k] = []; order.push(k) } by[k].push(fresh[i]) }
    most = most || MOST_NOTES
    for (var round = 0; out.length < most; round++) {
        var any = false
        for (var j = 0; j < order.length && out.length < most; j++) if (by[order[j]][round]) { out.push(by[order[j]][round]); any = true }
        if (!any) break
    }
    return { show: out, say: out.filter(function (i) { return !silent || !silent(i) }).slice(0, MOST_SPOKEN), left: fresh.length - out.length }
}

// "23-8": from 23:00 until 08:00. "" = never
function night(span, hour) {
    var m = /^(\d{1,2})-(\d{1,2})$/.exec(String(span || ""))
    if (!m) return false
    var a = Number(m[1]), b = Number(m[2])
    return a === b ? false : a < b ? hour >= a && hour < b : hour >= a || hour < b
}

// why nothing is said now, in words for the card, or "" when it may speak. In a call or a game a voice would be worse than useless
function hushed(s) {
    if (s.locked) return qsTr("the screen is locked")
    if (s.dnd) return qsTr("Do not disturb is on")
    if (s.mic) return qsTr("your microphone is in use")
    if (s.sharing) return qsTr("you are sharing your screen")
    if (s.game) return qsTr("you are playing a game")
    if (s.quiet) return qsTr("your profile keeps alerts quiet")
    if (s.radio) return qsTr("the radio is on")
    if (night(s.night, s.hour)) return qsTr("it is your quiet time")
    return ""
}

// one source as it is kept in layout.news.sources, or null
// some to start with, one press each. what: what find() is given; call: its name, when the feed's own is a mouthful; url: how the feed is known afterwards
var IDEAS = [
    { name: "Arch Linux news", what: "https://archlinux.org/feeds/news/" },
    { name: "GamingOnLinux", what: "https://www.gamingonlinux.com/article_rss.php" },
    { name: "Linux gaming group", what: "!linux_gaming@lemmy.world", url: "https://lemmy.world/feeds/c/linux_gaming.xml?sort=New" },
    { name: "Phoronix", what: "https://www.phoronix.com/rss.php" },
    { name: "Hyprland versions", what: "https://github.com/hyprwm/Hyprland", url: "https://github.com/hyprwm/Hyprland/releases.atom" },
    { name: "Hyprland in the news", what: "#Hyprland", url: "https://news.google.com/rss/search?q=Hyprland+when:2d&hl=en-US&gl=US&ceid=US:en" },
    { name: "Unixporn group", what: "!unixporn@lemmy.ml", url: "https://lemmy.ml/feeds/c/unixporn.xml?sort=New" },
    { name: "GitHub trending", what: "https://mshibanami.github.io/GitHubTrendingRSS/daily/all.xml", call: "GitHub trending" },
    { name: "GitHub news", what: "https://github.blog/feed/" },
    { name: "Big news from NPR", what: "https://feeds.npr.org/1001/rss.xml", call: "NPR News" },
    { name: "The Rest Is History podcast", what: "https://feeds.megaphone.fm/GLT4787413333" },
    { name: "No Such Thing As A Fish, facts podcast", what: "https://audioboom.com/channels/2399216.rss" },
    { name: "Odd places, Atlas Obscura", what: "https://www.atlasobscura.com/feeds/latest", call: "Atlas Obscura" },
    { name: "Hacker News, the biggest", what: "https://hnrss.org/frontpage?points=300" },
    { name: "Quanta science", what: "https://www.quantamagazine.org/feed/" }]
function ideas(list) { return IDEAS.filter(function (i) { return !(list || []).some(function (s) { return s.url === (i.url || i.what) }) }) }
function source(o) {
    if (!o || typeof o !== "object" || !/^https?:\/\/[^\s]{3,2000}$/.test(o.url) || KINDS.indexOf(o.kind) < 0) return null
    var name = String(o.name || "").replace(/[\x00-\x1f]/g, " ").trim().slice(0, 60)
    var s = { kind: o.kind, url: o.url, name: name || o.url.replace(/^https?:\/\/(www\.)?/, "").split("/")[0].slice(0, 60) }
    if (o.quiet === true) s.quiet = true
    return s
}
function add(list, o) {
    var s = source(o), l = list || []
    if (!s || l.length >= 40 || l.some(function (x) { return x.url === s.url })) return null
    return l.concat([s])
}

function parse(text) { try { var j = JSON.parse(text); return j && typeof j === "object" ? j : null } catch (e) { return null } }

// "NOW 1 8.4" -> { n: 1, ms: 8400 }
function now(l) { var m = /^NOW (\d+) ([\d.]+)$/.exec(String(l)); return m ? { n: Number(m[1]), ms: Math.round(Number(m[2]) * 1000) } : null }
