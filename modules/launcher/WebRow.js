.pragma library

// WebRow — the launcher's [W] row: an address opens in your default browser (Zen shows it in Little Zen), other words are
// searched for on Google.

const SEARCH = "https://www.google.com/search?q="

// scheme URLs, or host.tld / localhost / IPv4 with an optional port and path, no spaces
function looksLikeUrl(q) {
    const s = String(q || "").trim()
    if (!s || /\s/.test(s)) return false
    if (/^(https?|file):\/\/\S+$/i.test(s)) return true
    return /^(localhost|\d{1,3}(\.\d{1,3}){3}|([a-z0-9-]+\.)+[a-z]{2,})(:\d{1,5})?([\/?#]\S*)?$/i.test(s)
}

function urlFor(q) {
    const s = String(q || "").trim()
    if (!s) return ""
    if (looksLikeUrl(s)) return /^[a-z]+:\/\//i.test(s) ? s : "https://" + s
    return SEARCH + encodeURIComponent(s)
}

// a launcher result row (smart-row shape, so the list delegate already knows how to draw it)
function row(q) {
    const s = String(q || "").trim()
    if (!s) return null
    const isUrl = looksLikeUrl(s)
    return { smart: true, web: true, kind: "[W]", url: urlFor(s), promoted: isUrl, id: "", icon: "", sub: "",
             name: isUrl ? "Open " + s : "Search the web for \"" + s + "\"" }
}
