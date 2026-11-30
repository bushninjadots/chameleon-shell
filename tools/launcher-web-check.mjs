// node tools/launcher-web-check.mjs — modules/launcher/WebRow.js URL detection and Little Zen URLs.
import { readFileSync } from "node:fs"
import vm from "node:vm"
const src = readFileSync(new URL("../modules/launcher/WebRow.js", import.meta.url), "utf8").replace(/^\.pragma library\s*/, "")
const W = {}
vm.runInNewContext(src + "\nthis.looksLikeUrl = looksLikeUrl; this.urlFor = urlFor; this.row = row", W)
let fail = 0
const eq = (name, got, want) => { if (got !== want) { fail++; console.log("FAIL", name, JSON.stringify(got), "!=", JSON.stringify(want)) } }
for (const u of ["github.com", "https://github.com/x", "news.ycombinator.com/item?id=1", "localhost:8080", "192.168.1.1", "http://a.b", "sub.example.co.uk/path#h"]) eq("url " + u, W.looksLikeUrl(u), true)
for (const t of ["firefox", "hello world", "v1.2", "", "   ", "github.com is down", "a.b c"]) eq("text " + t, W.looksLikeUrl(t), false)
eq("scheme kept", W.urlFor("http://x.org"), "http://x.org")
eq("https added", W.urlFor("github.com"), "https://github.com")
eq("search", W.urlFor("rust & qml"), "https://www.google.com/search?q=rust%20%26%20qml")
eq("empty row", W.row("  "), null)
eq("promoted", W.row("github.com").promoted, true)
eq("search row", W.row("qml shapes").name, 'Search "qml shapes" → Little Zen')
console.log(fail ? fail + " failing" : "all cases pass")
process.exit(fail ? 1 : 0)
