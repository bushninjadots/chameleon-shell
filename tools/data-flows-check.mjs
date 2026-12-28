#!/usr/bin/env node
// data-flows-check — docs/DATA-FLOWS.md names every address the shell can reach, and only addresses it still uses.
import { readFileSync, readdirSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const check = (name, ok, detail = "") => { if (!ok) failed++; console.log((ok ? "PASS " : "FAIL ") + name + (ok || !detail ? "" : "\n     " + detail)) }

// addresses that are names, credits or examples, never opened
const NOT_REACHED = new Set(["www.w3.org", "example.com", "hypr.land"])
const files = []
const walk = d => {
    for (const e of readdirSync(join(root, d), { withFileTypes: true })) {
        const p = d + "/" + e.name
        if (e.isDirectory()) { if (!/node_modules|__pycache__/.test(e.name)) walk(p) }
        else if (/\.(qml|js|mjs|py|sh)$/.test(e.name) && !/-check\.|^(preview|ci-)|audit-sweep/.test(e.name)) files.push(p)
    }
}
["services", "modules", "components", "tools", "integrations"].forEach(walk)
files.push("shell.qml", "install.sh")

const found = new Map()
for (const f of files) {
    for (const line of readFileSync(join(root, f), "utf8").split("\n")) {
        const code = line.replace(/^\s*(\/\/|#|\*).*$/, "").replace(/\s(\/\/|#)\s.*$/, "")
        for (const m of code.matchAll(/https?:(?:\\?\/){2}((?:[a-z0-9-]+\\?\.)+[a-z]{2,})/gi)) {
            const host = m[1].replace(/\\/g, "").toLowerCase()
            if (!NOT_REACHED.has(host) && !found.has(host)) found.set(host, f)
        }
    }
}
const doc = readFileSync(join(root, "docs/DATA-FLOWS.md"), "utf8")
const named = new Set([...doc.matchAll(/`((?:[a-z0-9-]+\.)+(?:com|org|net|io|cc|land|dev|app|world|ml|fm|blog))`/g)].map(m => m[1]))
// a host is covered by its own name, or by the site it belongs to ("wallhaven.cc and its picture servers")
const covered = h => named.has(h) || [...named].some(n => h.endsWith("." + n) && n.split(".").length === 2)
const missing = [...found].filter(([h]) => !covered(h)).map(([h, f]) => h + "  (" + f + ")")
check(`all ${found.size} addresses in the code are in docs/DATA-FLOWS.md`, found.size > 15 && !missing.length, missing.join("\n     "))

// reached through another program, so the address is not in our code
const INDIRECT = new Set(["raw.githubusercontent.com", "aur.archlinux.org", "api.github.com", "pinterest.com"])
const gone = [...named].filter(n => !INDIRECT.has(n) && ![...found.keys()].some(h => h === n || h.endsWith("." + n)))
check("the document names no address the code dropped", !gone.length, gone.join(", "))
check("every music lookup asks the privacy switch first", ["LyricsService", "CoverService", "ArtistService", "MpdService"]
    .every(s => /\bonline\b/.test(readFileSync(join(root, "services/" + s + ".qml"), "utf8"))))
console.log(failed ? failed + " FAILED" : "all cases pass")
process.exit(failed ? 1 : 0)
