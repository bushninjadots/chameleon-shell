#!/usr/bin/env node
// inventory — what is in the tree and which checks touch it, as Markdown. It names the commit it was made from:
//   node tools/inventory.mjs > audit/INVENTORY-CURRENT.md
// "Named by a check" means a tools/*-check file mentions that file by name. It says where
// a test exists, not that everything in the file is tested.
import { execFileSync } from "node:child_process"
import { readFileSync } from "node:fs"
import { basename, dirname, join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const git = (...a) => execFileSync("git", ["-C", root, ...a], { encoding: "utf8", maxBuffer: 1 << 26 }).trim()
const files = git("ls-files", "shell.qml", "services", "components", "modules", "lock", "presets", "integrations", "tools", "matugen").split("\n")
    .filter(f => /\.(qml|js|mjs|py|sh|json|frag|vert)$/.test(f) && !/node_modules|contract-baseline/.test(f))
const checks = files.filter(f => /^tools\/.*(-check\.(mjs|py)|lint-contract\.mjs|audit-sweep-verify\.mjs)$/.test(f))
const said = checks.map(f => readFileSync(join(root, f), "utf8")).join("\n")
const rows = new Map()
for (const f of files) {
    if (checks.includes(f)) continue
    const dir = f.includes("/") ? dirname(f).split("/").slice(0, 2).join("/") : "(top)"
    const lines = readFileSync(join(root, f), "utf8").split("\n").length - 1
    const row = rows.get(dir) ?? { files: 0, lines: 0, big: ["", 0], named: 0 }
    row.files++; row.lines += lines
    if (lines > row.big[1]) row.big = [basename(f), lines]
    if (new RegExp("\\b" + basename(f).replace(/\.(qml|js|mjs)$/, "").replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "\\b").test(said)) row.named++
    rows.set(dir, row)
}
const total = [...rows.values()].reduce((a, r) => ({ files: a.files + r.files, lines: a.lines + r.lines, named: a.named + r.named }), { files: 0, lines: 0, named: 0 })
const presets = files.filter(f => /^presets\/[^/]+\.json$/.test(f)).map(f => basename(f, ".json"))
const dirty = git("status", "--porcelain", "--untracked-files=no") ? " with changes not committed yet" : ""
console.log(`# Inventory

Made by \`node tools/inventory.mjs\` from commit \`${git("rev-parse", "--short", "HEAD")}\`${dirty}, ${git("log", "-1", "--format=%cs")}. Do not edit it; run it again.

${total.files} files, ${total.lines} lines, ${checks.length} checks, ${presets.length} presets (${presets.join(", ")}).

"Named by a check" says that a check mentions the file, not that everything in it is tested.
What needs a real desktop: [TESTING.md](../docs/TESTING.md).

| Folder | Files | Lines | Longest file | Named by a check |
|---|---:|---:|---|---:|`)
for (const [dir, r] of [...rows].sort()) console.log(`| ${dir} | ${r.files} | ${r.lines} | ${r.big[0]} (${r.big[1]}) | ${r.named} |`)
