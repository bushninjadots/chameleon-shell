#!/usr/bin/env node
// start-mouse-check — START & MOUSE: every corner action is known to the validator, to Settings and to modules/HotCorners.qml;
// a pointer theme or an app id that could be more than a name is refused; the theme list reads only what is there.
import { execFileSync } from "node:child_process"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = p => readFileSync(join(root, p), "utf8")
const load = (p, names) => new Function(read(p).replace(/^\.(pragma|import).*$/gm, "") + "\nreturn {" + names + "}")()
let failed = 0, n = 0
const ok = (what, pass) => { n++; if (!pass) { failed++; console.log("FAIL " + what) } }

const C = load("services/settings/Corners.js", "ACTIONS, PLACES, WAITS, action, after, used, counts, waitOf")
const V = load("services/state/StateValidator.js", "hotCorners")
const ids = C.ACTIONS.map(a => a.v)
for (const p of C.PLACES) ok("validator knows the same actions for " + p.v, JSON.stringify(V.hotCorners[p.v]) === JSON.stringify(ids))
ok("same waits", JSON.stringify(V.hotCorners.wait) === JSON.stringify(Object.keys(C.WAITS)))
const run = read("modules/HotCorners.qml"), icons = read("components/LineIcon.qml")
for (const a of C.ACTIONS.slice(1)) {
    ok(`HotCorners.qml runs ${a.v}`, run.includes(`what === "${a.v}"`))
    ok(`LineIcon draws ${a.icon}`, new RegExp(`\\b${a.icon}\\b`).test(icons))
}
let at = "none"; const seen = ids.map(() => (at = C.after(at)))
ok("clicking a corner goes through every action and back", new Set(seen).size === ids.length && at === "none")
ok("only corners that do something get a window", JSON.stringify(C.used({ tl: "lock", tr: "none", bl: "gone" })) === '["tl"]' && C.used(undefined).length === 0)
ok("a pointer given back by a closing panel or a lock is no visit", C.counts(5000, false) && !C.counts(300, false) && !C.counts(5000, true))

const src = read("services/state/StateValidator.js")
const rule = key => { const m = src.match(new RegExp(`"${key}"[^\\n]*?(/\\^.*?\\$/)\\.test`)); return m && new Function("return " + m[1])() }
const theme = rule("pointer\\.theme"), app = rule("startApps")
for (const good of ["", "Bibata-Modern-Ice", "Adwaita", "My cursors (dark)"]) ok("theme taken: " + good, theme?.test(good))
for (const bad of ["-x", "a;b", 'a"b', "../x", "a\nb", "$(x)"]) ok("theme refused: " + JSON.stringify(bad), theme && !theme.test(bad))
for (const good of ["firefox", "org.gnome.Nautilus", "Some App"]) ok("app taken: " + good, app?.test(good))
for (const bad of ["", "../x", "-x", "a/b", "a\nb"]) ok("app refused: " + JSON.stringify(bad), app && !app.test(bad))

const home = mkdtempSync(join(tmpdir(), "cursor-themes-"))
try {
    const icons = join(home, "share/icons")
    for (const d of ["Good/cursors", "Hypr", "default/cursors", "NoCursors/48x48", "bad;name/cursors"]) mkdirSync(join(icons, d), { recursive: true })
    writeFileSync(join(icons, "Good/index.theme"), "[Icon Theme]\nName=Good one\n")
    writeFileSync(join(icons, "Hypr/manifest.hl"), "name = Hypr one\n")
    const out = JSON.parse(execFileSync("python3", ["-I", join(root, "tools/cursor-themes.py")], { env: { ...process.env, HOME: home, XDG_DATA_HOME: join(home, "share"), XDG_DATA_DIRS: join(home, "none") }, encoding: "utf8" }))
    ok("theme list: " + JSON.stringify(out), JSON.stringify(out) === '[{"id":"Good","name":"Good one"},{"id":"Hypr","name":"Hypr one"}]')
} finally { rmSync(home, { recursive: true, force: true }) }

console.log(failed ? `start-mouse: ${failed} of ${n} failed` : `PASS start-mouse: ${n} checks`)
process.exit(failed ? 1 : 0)
