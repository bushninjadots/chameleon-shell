#!/usr/bin/env node
// qml-comment-check — finds QML property assignments swallowed by a trailing // comment, e.g.
//   to: 64;   // note step: 1; unit: "px"     ← step and unit are now part of the comment
// Flags a trailing comment that contains two or more "name: value;" assignments. Run: node tools/qml-comment-check.mjs
import { readdirSync, readFileSync, statSync } from "node:fs"
import { join, relative } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const skip = new Set([".git", ".worktrees", ".superpowers", "node_modules", "state", "docs"])
const files = []
const walk = d => { for (const n of readdirSync(d)) { if (skip.has(n)) continue; const p = join(d, n); const s = statSync(p); if (s.isDirectory()) walk(p); else if (n.endsWith(".qml")) files.push(p) } }
walk(root)
const assign = /\b[a-zA-Z_][\w.]*\s*:\s*[^;:/]+;/g
let hits = 0
for (const f of files) {
    readFileSync(f, "utf8").split("\n").forEach((line, i) => {
        const m = line.match(/;\s*\/\/(.*)$/)
        if (m && (m[1].match(assign) || []).length >= 2) { hits++; console.log(relative(root, f) + ":" + (i + 1) + ": assignments inside a trailing comment: " + m[1].trim()) }
    })
}
console.log(hits ? hits + " swallowed-assignment line(s)" : "no swallowed assignments")
process.exit(hits ? 1 : 0)
