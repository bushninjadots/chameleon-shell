#!/usr/bin/env node
// lint-contract — tripwire for the ARCHITECTURE.md §2–3 rules (file ceilings, no hex, no sh -c, no literal font
// sizes, no JSON clone, hyprctl only through the bridge). Regex + a small comment/string scanner, not a QML parser.
// A ratchet, not a cleanup: tools/contract-baseline.json freezes today's per-file counts; a check fails only when a
// file's count for a rule goes UP.
//   node tools/lint-contract.mjs                 files changed vs HEAD (working tree + untracked)   [default];
//                                                a clean tree (CI's checkout) checks every file instead of none
//   node tools/lint-contract.mjs --staged        staged files, read from the index (pre-commit hook)
//   node tools/lint-contract.mjs --files a b     just these files
//   node tools/lint-contract.mjs --all --report  whole tree, summary per rule, always exit 0
//   node tools/lint-contract.mjs --all --update-baseline   refreeze the baseline after a green wave
// Output: path:line  Rn  message. Exit 1 when a count rose over the baseline, 0 otherwise.
import { readFileSync, writeFileSync, readdirSync, statSync, existsSync } from "node:fs"
import { join, relative } from "node:path"
import { fileURLToPath } from "node:url"
import { execFileSync } from "node:child_process"

const root = fileURLToPath(new URL("..", import.meta.url))
const baselinePath = join(root, "tools/contract-baseline.json")
const args = process.argv.slice(2)
const has = f => args.includes(f)

// ── rules ──────────────────────────────────────────────────────────────────────────────────────────
// ceilings by path; the first match wins (ARCHITECTURE.md §2)
const CEILINGS = [
    [p => p === "services/Hypr.qml", 420],
    [p => p.startsWith("services/") && /\.(qml|js)$/.test(p), 350],
    [p => p.startsWith("components/") && /\.(mjs|js)$/.test(p), 480],
    [p => p.startsWith("components/") && p.endsWith(".qml"), 250],
    [p => p === "modules/DynamicBar.qml", 720],
    [p => p.startsWith("modules/") && /\.(qml|js)$/.test(p), 350],
    [p => p === "lock/shell.qml", 280],
]
const inTools = p => p.startsWith("tools/") || p.endsWith(".mjs")
const HEX_OK = p => p === "services/Theme.qml" || p === "services/state/ThemeState.qml" || p.startsWith("services/theme/")
    || p.startsWith("lock/") || p.startsWith("matugen/") || p.startsWith("presets/") || p.startsWith("components/shaders/")
    || p.startsWith("integrations/") || inTools(p)
const LINE_RULES = [
    { id: "R2", msg: "hex colour outside the token pipeline: use Theme.*", skip: HEX_OK, strings: true,
      re: /["'`]#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})["'`]/ },
    { id: "R3", msg: "shell string (sh -c / bash -c): pass an argv array to tools/*", skip: inTools, strings: true,
      re: /["'`](?:ba|z|fi)?sh["'`]\s*,\s*["'`]-c["'`]|["'`](?:ba|z)?sh -c\b/ },
    { id: "R4", msg: "literal font size: use Theme.sizeXs..sizeXl", skip: p => inTools(p) || p.startsWith("components/shaders/"),
      re: /\bfont\.pixelSize\s*:\s*-?\d/ },
    { id: "R5", msg: "JSON.parse(JSON.stringify(...)): use ShellState.clone()", skip: inTools, re: /JSON\.parse\s*\(\s*JSON\.stringify\s*\(/ },
    { id: "R6", msg: "hyprctl outside the Hypr bridge: go through services/Hypr.qml", strings: true,
      skip: p => inTools(p) || p === "services/Hypr.qml" || p.startsWith("services/hypr/"), re: /["'`]hyprctl["'`\s]/ },
    // circles, pills and slider tracks write width / 2 or height / 2; the literal ones there were are in the baseline
    { id: "R7", msg: "fixed corner radius: use Theme.corner(px), or width / 2 for a circle", skip: p => inTools(p) || p.startsWith("lock/"),
      re: /(?<![\w.])(?:radius|cornerRadius|controlRadius|radiusOverride)\s*:\s*(?:[2-9]|1\.[5-9]|[1-9]\d+)(?:\.\d+)?\s*(?:[;}]|$)/ },
    { id: "R8", msg: "gap off the spacing scale (0 1 2 3 4 6 8 10 12 16 20 24 32)", skip: p => inTools(p) || p.startsWith("lock/"),
      re: /(?<![\w.])(?:spacing|rowSpacing|columnSpacing|margins|(?:left|right|top|bottom)(?:Margin|Padding)|padding)\s*:\s*(?!(?:0|1|2|3|4|6|8|10|12|16|20|24|32)\b)\d+\s*(?:[;,}]|[a-z]|$)/ },
]
const SCANNED = p => /\.(qml|js|mjs)$/.test(p) && /^(services|components|modules|lock|shell\.qml)/.test(p)

// strip comments; with keepStrings false, also blank out string contents (so "// a" in a string is kept as text)
function codeLines(text) {
    const out = []
    let inBlock = false
    for (const raw of text.split("\n")) {
        let s = "", q = ""
        for (let i = 0; i < raw.length; i++) {
            const c = raw[i], n = raw[i + 1]
            if (inBlock) { if (c === "*" && n === "/") { inBlock = false; i++ } continue }
            if (q) { s += c; if (c === "\\") { s += n || ""; i++ } else if (c === q) q = ""; continue }
            if (c === "/" && n === "/") break
            if (c === "/" && n === "*") { inBlock = true; i++; continue }
            if (c === '"' || c === "'" || c === "`") q = c
            s += c
        }
        out.push(s)
    }
    return out
}

function check(path, text) {
    const found = []
    const lines = text.split("\n")
    const n = text.endsWith("\n") ? lines.length - 1 : lines.length
    for (const [match, max] of CEILINGS) if (match(path)) {
        if (n > max) found.push({ rule: "R1", line: n, msg: "file is " + n + " lines, ceiling " + max })
        break
    }
    const code = codeLines(text)
    code.forEach((line, i) => {
        for (const r of LINE_RULES) if (!r.skip(path) && r.re.test(line)) found.push({ rule: r.id, line: i + 1, msg: r.msg })
    })
    return found
}

// ── file sets ──────────────────────────────────────────────────────────────────────────────────────
const git = (...a) => execFileSync("git", a, { cwd: root, encoding: "utf8" })
function walk(dir, acc) {
    for (const n of readdirSync(join(root, dir))) {
        if (n.startsWith(".") || n === "node_modules") continue
        const p = dir ? dir + "/" + n : n
        if (statSync(join(root, p)).isDirectory()) walk(p, acc); else acc.push(p)
    }
    return acc
}
let paths, read = p => readFileSync(join(root, p), "utf8")
if (has("--all")) paths = walk("", []).filter(p => !/^(state|docs|design|data|audit)\//.test(p))
else if (has("--staged")) {
    paths = git("diff", "--cached", "--name-only", "--diff-filter=ACMR").split("\n").filter(Boolean)
    read = p => git("show", ":" + p)
} else if (has("--files")) paths = args.slice(args.indexOf("--files") + 1).filter(a => !a.startsWith("--")).map(p => relative(root, join(process.cwd(), p)))
else paths = [...new Set(git("diff", "HEAD", "--name-only", "--diff-filter=ACMR").split("\n")
                .concat(git("ls-files", "--others", "--exclude-standard").split("\n")).filter(Boolean))]
paths = paths.filter(p => SCANNED(p) && existsSync(join(root, p)))
// nothing changed (CI checks out a clean commit): the default mode used to check zero files and always pass
if (!paths.length && !has("--staged") && !has("--files"))
    paths = walk("", []).filter(p => !/^(state|docs|design|data|audit)\//.test(p) && SCANNED(p))

// ── run ────────────────────────────────────────────────────────────────────────────────────────────
const baseline = existsSync(baselinePath) ? JSON.parse(readFileSync(baselinePath, "utf8")) : {}
const counts = {}, byRule = {}
const findings = []
for (const p of paths) for (const f of check(p, read(p))) {
    findings.push(Object.assign({ path: p }, f))
    const k = p + "::" + f.rule
    counts[k] = (counts[k] || 0) + 1
    byRule[f.rule] = (byRule[f.rule] || 0) + 1
}

if (has("--update-baseline")) {
    if (!has("--all")) { console.error("--update-baseline needs --all"); process.exit(2) }
    const sorted = {}
    for (const k of Object.keys(counts).sort()) sorted[k] = counts[k]
    writeFileSync(baselinePath, JSON.stringify(sorted, null, 2) + "\n")
    console.log("baseline: " + Object.keys(sorted).length + " file/rule entries, " + findings.length + " findings frozen")
    process.exit(0)
}
if (has("--report")) {
    for (const r of Object.keys(byRule).sort()) console.log(r + "  " + byRule[r])
    console.log(findings.length + " findings in " + paths.length + " files (report only)")
    process.exit(0)
}

let rose = 0
for (const k of Object.keys(counts)) {
    const was = baseline[k] || 0
    if (counts[k] <= was) continue
    rose++
    const [p, rule] = k.split("::")
    console.log("── " + p + "  " + rule + ": " + was + " → " + counts[k])
    for (const f of findings) if (f.path === p && f.rule === rule) console.log(p + ":" + f.line + "  " + f.rule + "  " + f.msg)
}
console.log(rose ? rose + " rule count(s) rose over tools/contract-baseline.json" : "contract ok (" + paths.length + " files checked)")
process.exit(rose ? 1 : 0)
