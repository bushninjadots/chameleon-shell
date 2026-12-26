#!/usr/bin/env node
// app-open-check — everything the shell opens goes through tools/app-run.sh (its own scope: a shell restart never closes it),
// a Terminal=true app gets a terminal window, and no music lookup goes online while Privacy has them turned off.
// Run: node tools/app-open-check.mjs
import assert from "node:assert/strict"
import { chmodSync, mkdtempSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

// ── app-run.sh --term ──
const dir = mkdtempSync(join(tmpdir(), "app-open-"))
try {
    const bin = join(dir, "bin"), home = join(dir, "my repo")
    mkdirSync(bin); mkdirSync(home)
    const stub = name => { writeFileSync(join(bin, name), `#!/bin/bash\nprintf '%s|' ${name} "$PWD" "$@"\n`); chmodSync(join(bin, name), 0o755) }
    for (const tool of ["bash", "basename", "env"]) writeFileSync(join(bin, tool), `#!/bin/bash\nexec /usr/bin/${tool} "$@"\n`), chmodSync(join(bin, tool), 0o755)
    const run = (args, env = {}) => spawnSync("/bin/bash", [join(root, "tools/app-run.sh"), ...args], { cwd: dir, encoding: "utf8", env: { PATH: bin, ...env } })
    const none = run(["--term", "btop"])
    assert.equal(none.status, 4, "no terminal at all is a fault, not silence: " + none.stderr)
    assert.match(none.stderr, /no terminal found/)
    stub("alacritty")
    assert.equal(run(["--term", "btop", "a b"]).stdout, `alacritty|${dir}|-e|btop|a b|`, "another terminal is told what to run its own way")
    stub("mine")
    assert.equal(run(["--term", "btop"], { TERMINAL: "mine" }).stdout, `mine|${dir}|-e|btop|`, "$TERMINAL goes before the guesses")
    stub("kitty")
    assert.equal(run(["--term", "nvim", "a b"], { TERMINAL: "mine" }).stdout, `kitty|${dir}|nvim|a b|`, "kitty is the shell's own terminal")
    assert.equal(run(["--dir", home, "--term"]).stdout, `kitty|${home}|`, "no command: the terminal itself, in that folder")
    stub("plain")
    assert.equal(run(["--dir", home, "plain", "x"]).stdout, `plain|${home}|x|`, "an ordinary app starts as before")
} finally { rmSync(dir, { recursive: true, force: true }) }

// ── no other way out ──
const walk = d => readdirSync(join(root, d), { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(d + "/" + e.name) : e.name.endsWith(".qml") ? [d + "/" + e.name] : [])
for (const f of ["modules", "services", "components"].flatMap(walk)) {
    const s = read(f)
    assert.ok(!/execDetached\(\["(xdg-open|kitty|gtk-launch)"/.test(s), f + " starts an app inside the shell's own service: use AppCatalog.open / terminal / start")
    assert.ok(!/openUrlExternally\(/.test(s), f + ": use AppCatalog.open")
    if (f !== "services/AppCatalog.qml") assert.ok(!/\.execute\(\)/.test(s), f + ": use AppCatalog.start (DesktopEntry.execute ignores Terminal=true)")
}
assert.match(read("services/AppCatalog.qml"), /entry\.runInTerminal \? \["--term"\]/)

// ── music lookups follow Privacy ──
for (const f of ["CoverService", "ArtistService"]) {
    const s = read(`services/${f}.qml`)
    assert.match(s, /readonly property bool online: .*mediaOnline !== false/, f + " knows the switch")
    assert.match(s, /if \(!online/, f + " asks nothing while it is off")
}
assert.match(read("services/MpdService.qml"), /MprisService\.online/, "the library's covers too")
assert.ok(!/CoverService/.test(read("modules/widgets/MediaOrbWidget.qml")), "the media widget shows MprisService's cover, it looks nothing up itself")

// ── lyrics: no lookup for a song with no name or while offline, and the current song is asked for again once allowed ──
const words = read("services/LyricsService.qml")
assert.match(words, /onOnlineChanged/, "turning lookups back on fetches the words of the song that plays")

// ── a replaced notification (notify-send -r, a chat, a download) changes the same object: its new words must be read ──
const notes = read("services/NotificationService.qml")
assert.match(notes, /for \(const s of root\._parts\) n\[s \+ "Changed"\]\.connect/, "each part that can be replaced is watched")
for (const part of ["summary", "body", "urgency", "actions"]) assert.ok(notes.match(/_parts: \[(.*)\]/)[1].includes(`"${part}"`), part)
console.log("app-open-check: OK")
