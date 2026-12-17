.pragma library

// EmojiData — the launcher's `:` mode: curated emoji, symbols and Nerd Font dev glyphs (the glyphs need a Nerd
// Font; the shell's JetBrains Mono Nerd Font has them). rankEmoji(term[, extra]) → up to 20 smart rows.
// `extra` (optional) is the full emojis.json index ({emoji, name, keywords}) LauncherSources loads: its matches
// rank after the curated ones, so the `:` mode still finds any emoji.

var LIST = [
    ["🚀", "rocket", "launch ship deploy release fast"],
    ["🔥", "fire", "hot lit flame burn trending"],
    ["✅", "check", "done ok yes tick success pass"],
    ["❌", "cross", "no fail error wrong x cancel"],
    ["⚠️", "warn", "warning caution alert danger"],
    ["🐛", "bug", "bug issue defect insect debug"],
    ["✨", "sparkles", "new shiny magic feature clean"],
    ["⚡", "bolt", "zap lightning fast power energy"],
    ["⚙", "gear", "settings config cog options"],
    ["🔒", "lock", "secure locked private security"],
    ["🔓", "unlock", "open unlocked public"],
    ["🔑", "key", "password secret auth credential"],
    ["🌿", "git branch", "branch herb leaf git"],
    ["☕", "coffee", "tea break cafe morning"],
    ["❤", "heart", "love like red favourite"],
    ["👀", "eyes", "look see watch review"],
    ["👍", "thumbsup", "ok yes approve like good"],
    ["👎", "thumbsdown", "no dislike bad reject"],
    ["🎉", "party", "tada celebrate congrats release"],
    ["⭐", "star", "favourite rating important"],
    ["💻", "code", "laptop computer dev programming"],
    ["📁", "folder", "directory files dir"],
    ["📄", "file", "document page doc"],
    ["📝", "memo", "note write edit pencil docs"],
    ["🕒", "clock", "time hour schedule"],
    ["📅", "calendar", "date day schedule event"],
    ["☀", "sun", "sunny day weather light"],
    ["🌙", "moon", "night dark sleep"],
    ["☁", "cloud", "weather cloudy server"],
    ["🌧", "rain", "weather rainy wet"],
    ["❄", "snow", "snowflake cold winter"],
    ["🎵", "music", "note song audio sound"],
    ["🎧", "headphones", "music audio listen"],
    ["🔊", "speaker", "volume sound loud audio"],
    ["🔇", "mute", "silent volume off quiet"],
    ["📷", "camera", "photo picture screenshot"],
    ["🎬", "clapper", "movie film video record"],
    ["↗", "arrow-tr", "arrow up right northeast external link"],
    ["→", "arrow-r", "arrow right next"],
    ["←", "arrow-l", "arrow left back previous"],
    ["↑", "arrow-u", "arrow up"],
    ["↓", "arrow-d", "arrow down"],
    ["⇄", "arrows swap", "swap exchange switch"],
    ["↻", "refresh", "reload redo cycle"],
    ["◆", "diamond", "shape bullet"],
    ["●", "dot", "bullet circle point"],
    ["○", "ring", "circle empty bullet"],
    ["■", "block", "square shape solid"],
    ["□", "box", "square empty checkbox"],
    ["▲", "triangle up", "up caret"],
    ["▼", "triangle down", "down caret"],
    ["•", "bullet", "dot list"],
    ["…", "ellipsis", "dots more etc"],
    ["—", "em dash", "dash line"],
    ["·", "middle dot", "separator interpunct"],
    ["✓", "checkmark", "tick done"],
    ["✗", "ballot x", "cross no"],
    ["×", "times", "multiply cross"],
    ["÷", "divide", "division"],
    ["±", "plus minus", "tolerance"],
    ["≈", "approx", "about equal"],
    ["≠", "not equal", "unequal"],
    ["≤", "less equal", "lte"],
    ["≥", "greater equal", "gte"],
    ["∞", "infinity", "forever endless"],
    ["°", "degree", "temperature angle"],
    ["€", "euro", "money currency"],
    ["£", "pound", "money currency gbp"],
    ["$", "dollar", "money currency usd"],
    ["©", "copyright", "legal"],
    ["™", "trademark", "tm"],
    ["🧪", "test", "lab experiment testing"],
    ["🧹", "broom", "cleanup chore tidy"],
    ["🔧", "wrench", "fix tool repair"],
    ["🔨", "hammer", "build tool"],
    ["🛠", "tools", "build fix maintenance"],
    ["📦", "package", "box release dependency npm"],
    ["🏷", "tag", "label version release"],
    ["🔖", "bookmark", "save mark"],
    ["📌", "pin", "pinned important"],
    ["🔗", "link", "url chain"],
    ["🔍", "search", "find magnify look"],
    ["💡", "idea", "lightbulb tip hint"],
    ["📈", "chart up", "growth increase graph stats"],
    ["📉", "chart down", "decrease drop graph"],
    ["🗑", "trash", "delete remove bin"],
    ["♻", "recycle", "refactor reuse"],
    ["🚧", "construction", "wip work in progress"],
    ["🩹", "bandage", "patch fix minor"],
    ["💥", "boom", "breaking crash explosion"],
    ["🎨", "palette", "art style design color theme"],
    ["🧠", "brain", "think smart ai"],
    ["🤖", "robot", "bot ai agent automation"],
    ["👋", "wave", "hello hi bye"],
    ["🙏", "pray", "thanks please"],
    ["😀", "grin", "smile happy"],
    ["😂", "joy", "laugh lol"],
    ["😅", "sweat smile", "phew nervous"],
    ["🤔", "thinking", "hmm consider"],
    ["😴", "sleep", "tired zzz"],
    ["😎", "cool", "sunglasses"],
    ["🤯", "mind blown", "wow shocked"],
    ["💀", "skull", "dead lol"],
    ["\uf418", "nf git branch", "nerd font git branch dev glyph"],
    ["\uf1d3", "nf git", "nerd font git logo glyph"],
    ["\uf09b", "nf github", "nerd font github octocat glyph"],
    ["\uf489", "nf terminal", "nerd font terminal shell console glyph"],
    ["\ue7a8", "nf rust", "nerd font rust lang glyph"],
    ["\ue73c", "nf python", "nerd font python lang glyph"],
    ["\ue781", "nf javascript", "nerd font javascript js lang glyph"],
    ["\uf308", "nf docker", "nerd font docker container glyph"],
    ["\uf303", "nf arch linux", "nerd font arch linux distro glyph"],
    ["\ue712", "nf linux", "nerd font linux tux penguin glyph"],
    ["\ue62b", "nf vim", "nerd font vim neovim editor glyph"]
]

// exact title > title prefix > word prefix in title > keyword exact > keyword prefix > substring; -1 = no match
function score(q, title, keywords) {
    var t = String(title).toLowerCase()
    if (!q) return 0
    if (t === q) return 1000
    if (t.indexOf(q) === 0) return 820 - Math.min(80, t.length - q.length)
    var words = (t + " " + String(keywords).toLowerCase()).split(/[\s\-_]+/)
    var best = -1
    for (var i = 0; i < words.length; i++) {
        var w = words[i]
        if (!w) continue
        var inTitle = i < t.split(/[\s\-_]+/).length
        if (w === q) best = Math.max(best, inTitle ? 760 : 700)
        else if (w.indexOf(q) === 0) best = Math.max(best, (inTitle ? 640 : 560) - Math.min(60, w.length - q.length))
    }
    if (best < 0 && (t + " " + keywords).toLowerCase().indexOf(q) >= 0) best = 300
    return best
}

function rankEmoji(term, extra) {
    var q = String(term || "").trim().toLowerCase()
    var out = [], seen = {}
    for (var i = 0; i < LIST.length; i++) {
        var e = LIST[i]
        var sc = q ? score(q, e[1], e[2]) : 100 - i * 0.01
        if (sc < 0) continue
        seen[e[0]] = true
        out.push({ smart: true, palette: "emoji", kind: "EMOJI", name: e[0] + "  " + e[1], sub: e[2],
                   payload: { glyph: e[0], title: e[1] }, score: sc })
    }
    if (q && Array.isArray(extra)) {
        for (var j = 0; j < extra.length; j++) {
            var x = extra[j]
            if (!x || !x.emoji || seen[x.emoji]) continue
            var kw = Array.isArray(x.keywords) ? x.keywords.join(" ") : String(x.keywords || "")
            var s2 = score(q, x.name || "", kw)
            if (s2 < 0) continue
            seen[x.emoji] = true
            out.push({ smart: true, palette: "emoji", kind: "EMOJI", name: x.emoji + "  " + x.name, sub: kw,
                       payload: { glyph: x.emoji, title: String(x.name || "") }, score: s2 * 0.8 })
        }
    }
    out.sort(function (a, b) { return b.score - a.score })
    return out.slice(0, 20)
}
