#!/usr/bin/env node
// chameleon-doctor — offline settings check and recovery (works with the shell stopped, e.g. from a TTY).
//   node tools/chameleon-doctor.mjs [--check]   run services/state/Invariants.js on state/*.json; exit 1 on a fatal finding
//   node tools/chameleon-doctor.mjs --fix       move each file with a fatal finding (or bad JSON) to state/<f>.json.bad.<ts>;
//                                               the shell then starts that domain from its defaults
//   node tools/chameleon-doctor.mjs --restore [n]   copy the newest snapshot that differs (or good-n) over state/*.json
//   node tools/chameleon-doctor.mjs --snapshot  save a snapshot of the current files
//   node tools/chameleon-doctor.mjs --list      list snapshots
// --state <dir> points at another state folder (a QA copy). Files are read raw: keys a file does not set are skipped.
import { readFileSync, existsSync, renameSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { execFileSync } from "node:child_process"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const args = process.argv.slice(2)
const opt = f => args.includes(f)
const dir = opt("--state") ? args[args.indexOf("--state") + 1] : join(root, "state")
const snap = (...a) => { try { process.stdout.write(execFileSync(join(root, "tools/state-snapshot.sh"), [a[0], dir, ...a.slice(1)], { encoding: "utf8" })); return 0 } catch (e) { process.stderr.write(String(e.stderr || e.message)); return e.status || 1 } }

if (opt("--restore")) {
    const n = args[args.indexOf("--restore") + 1]
    process.exit(snap("restore", ...(n && /^[1-9]$/.test(n) ? [n] : [])))
}
if (opt("--snapshot")) process.exit(snap("save", "doctor") === 2 ? 2 : 0)
if (opt("--list")) process.exit(snap("list"))

const I = {}
vm.runInNewContext(readFileSync(join(root, "services/state/Invariants.js"), "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(I, { check, fatal, line })", { I, JSON, isFinite })

const domains = {}, unreadable = []
for (const f of ["theme", "geometry", "layout", "hud", "hypr"]) {
    const p = join(dir, f + ".json")
    if (!existsSync(p)) continue
    try { domains[f] = JSON.parse(readFileSync(p, "utf8")) } catch (e) { unreadable.push(f) }
}
const findings = I.check(domains)
for (const f of unreadable) console.log("[fatal] " + f + ".json: not valid JSON (the shell already starts it from defaults)")
for (const f of findings) console.log(I.line(f))
const bad = new Set(I.fatal(findings).map(f => f.file).concat(unreadable))
if (!findings.length && !unreadable.length) console.log("settings ok (" + Object.keys(domains).length + " files)")

if (opt("--fix")) {
    const ts = Math.floor(Date.now() / 1000)
    for (const f of bad) {
        const p = join(dir, f + ".json")
        renameSync(p, p + ".bad." + ts)
        console.log("moved " + f + ".json → " + f + ".json.bad." + ts + " (starts from defaults)")
    }
    process.exit(0)
}
process.exit(bad.size ? 1 : 0)
