// install-check — install.sh from start to end, in throwaway homes with stand-ins for pacman, sudo and systemctl:
// a new computer, an update, a computer the owner set up by hand (nothing of theirs may change), and taking it out again.
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram } from "./check-env.mjs"

const root = join(dirname(fileURLToPath(import.meta.url)), "..")
const box = mkdtempSync(join(tmpdir(), "chameleon-install-"))
process.on("exit", () => rmSync(box, { recursive: true, force: true }))
const put = (path, text, mode) => { mkdirSync(dirname(path), { recursive: true }); writeFileSync(path, text); if (mode) chmodSync(path, mode) }
const sh = (cmd, args, opts = {}) => { const r = spawnSync(cmd, args, { encoding: "utf8", ...opts }); assert.equal(r.status, 0, `${cmd} ${args.join(" ")}\n${r.stdout}${r.stderr}`); return r.stdout.trim() }
const ID = ["-c", "user.name=check", "-c", "user.email=check@localhost", "-c", "commit.gpgsign=false"]

// a small repository with what the installer touches
const origin = join(box, "origin")
mkdirSync(origin)
for (const f of ["install.sh", "tools/install-config.py", "tools/rescue.sh", "tools/starter.py", "tools/idle-settings.sh", "presets/rounded-islands.json", "presets/wallpapers"]) { mkdirSync(dirname(join(origin, f)), { recursive: true }); cpSync(join(root, f), join(origin, f), { recursive: true }) }
put(join(origin, "shell.qml"), "// shell\n"); put(join(origin, "modules/a.qml"), "// a\n"); put(join(origin, ".gitignore"), "state/*.json\n__pycache__/\n")
put(join(origin, "tools/subject-helper.sh"), '#!/bin/sh\necho "subject" >> "$LOG"\n', 0o755)
put(join(origin, "tools/milkdrop.sh"), '#!/bin/sh\necho "milkdrop $*" >> "$LOG"\n', 0o755)
put(join(origin, "tools/register-image-viewer.sh"), '#!/bin/sh\necho "viewer" >> "$LOG"\n', 0o755)
const commit = msg => { sh("git", ["-C", origin, "add", "-A"]); sh("git", ["-C", origin, ...ID, "commit", "-qm", msg]) }
sh("git", ["init", "-q", "-b", "main", origin]); commit("one")

// programs: only these exist (no host desktop packages like satty/awww leaking in from /usr/bin)
const bin = join(box, "bin")
mkdirSync(bin, { recursive: true })
const stub = (name, body) => put(join(bin, name), "#!/bin/bash\n" + body + "\n", 0o755)
const BASE_TOOLS = [
    "bash", "sh", "env", "git", "python3", "sed", "grep", "ls", "mkdir", "rm", "cp", "mv", "cat", "chmod", "ln",
    "readlink", "dirname", "basename", "id", "head", "tail", "sort", "wc", "pgrep", "setsid", "tr", "cut", "tee",
    "uname", "touch", "sleep", "test", "printf", "find", "xargs", "stat", "date", "true", "false", "mktemp", "which",
]
for (const tool of BASE_TOOLS) {
    const found = spawnSync("which", [tool], { encoding: "utf8" }).stdout.trim()
    if (found && !existsSync(join(bin, tool))) symlinkSync(found, join(bin, tool))
}
stub("sudo", 'echo "sudo $*" >> "$LOG"; "$@"')
stub("pacman", `case "$1" in
  -T) shift; for p; do grep -qx "$p" "$HOME/packages" 2>/dev/null || echo "$p"; done ;;
  -Si) [[ "$2" != awww ]] ;;
  -Qq) false ;;
  -S) shift; for p; do [[ "$p" == -* ]] || echo "$p" >> "$HOME/packages"; done ;;
esac`)
stub("systemctl", 'echo "systemctl $*" >> "$LOG"; [[ "$*" != *" cat "* ]] || [[ -f "$HOME/.config/systemd/user/chameleon.service" ]]')
stub("hyprctl", "echo '[]'")
for (const n of ["qs", "quickshell", "xdg-mime"]) stub(n, "exit 0")

const home = name => { const h = join(box, name); put(join(h, "log"), ""); return h }
const install = (h, ...args) => {
    const env = { HOME: h, LOG: join(h, "log"), PATH: bin, LANG: "C.UTF-8", CHAMELEON_REPO: "file://" + origin, CHAMELEON_INSTALL_AS_ROOT: "1", XDG_RUNTIME_DIR: h }
    const r = spawnSync("setsid", ["-w", "bash", "-s", "--", ...args], { encoding: "utf8", env, input: readFileSync(join(root, "install.sh")) })   // as curl … | bash, with no terminal
    return { code: r.status, out: r.stdout + r.stderr }
}
const read = (h, f) => readFileSync(join(h, f), "utf8")
const shell = ".config/quickshell/chameleon", lua = ".config/hypr/hyprland.lua", own = ".config/hypr/chameleon.lua", unit = ".config/systemd/user/chameleon.service", matugen = ".config/matugen/config.toml"

{   // a new computer
    const h = home("new"), config = 'local mod = "SUPER"\nhl.bind(mod .. " + W", hl.dsp.exec_cmd("firefox"))\n-- hl.bind("SUPER + N", x)\n'
    put(join(h, lua), config)
    assert.equal(install(h).code, 1, "no terminal and no --yes: it must not guess")
    let r = install(h, "--dry-run", "--yes")
    assert.equal(r.code, 0, r.out)
    assert.ok(!existsSync(join(h, shell)) && read(h, lua) === config && !/sudo/.test(read(h, "log")), "a dry run changes nothing")
    r = install(h, "--yes")
    assert.equal(r.code, 0, r.out)
    assert.ok(existsSync(join(h, shell, "shell.qml")) && existsSync(join(h, unit)), r.out)
    assert.match(read(h, "log"), /sudo pacman -S --needed --noconfirm .*satty/)
    for (const p of ["hypridle", "fish", "gallery-dl"]) assert.ok(hasProgram(p) || read(h, "packages").split("\n").includes(p), p + " comes with the shell")
    assert.match(r.out, /do not have: awww/)
    assert.ok(read(h, lua).startsWith(config) && read(h, lua + ".before-chameleon") === config)
    assert.ok(!read(h, own).includes('"SUPER + W"') && read(h, own).includes('"SUPER + N"'), "a key in use stays the user's; a commented one is free")
    assert.ok(read(h, own).includes('"SUPER + M", "Tools: Full-screen music player"') && !read(h, own).includes(" | "), "a key with a second choice gets one of them")
    assert.match(read(h, own), /pgrep -u .*wl-paste/, "clipboard watcher is guarded against duplicates")
    assert.match(read(h, matugen), /\[templates\.chameleon\]/)
    const st = install(h, "status")
    assert.equal(st.code, 0, st.out)
    assert.match(st.out, /Hyprland: ours/)
    assert.match(st.out, /Matugen:\s+ours/)
    assert.doesNotMatch(read(h, "log"), /^(subject|viewer|milkdrop)/m, "large extras are opt-in")
    assert.match(read(h, ".local/state/chameleon/installer.conf"), /capture=y\n[^]*subject=n/)

    // the look somebody new starts with: a bar with ways in, and a wallpaper waiting for the first login
    const start = JSON.parse(read(h, join(shell, "state/layout.json")))
    const placed = Object.values(start.bars).flatMap(b => [...["left", "center", "right", "top", "bottom"].flatMap(k => b[k] || []), ...(b.notches || []).flatMap(n => n.modules || [])])
    assert.deepEqual(placed.filter((k, i) => placed.indexOf(k) !== i), [], "nothing stands on the bars twice")
    for (const k of ["launcher", "workspaces", "pinned", "clock", "bento", "player", "tray", "net", "volume", "battery", "notifications", "settings"]) assert.ok(placed.includes(k), k + " is on a bar")
    assert.ok(start.games.placed && !("radio" in start), "no button for games that are not there")
    assert.match(start.clockFormat, /^ddd d MMM  (HH:mm|h:mm AP)$/)
    assert.ok(existsSync(join(h, ".local/state/chameleon/welcome")), "the keys are shown at the first login")
    assert.match(read(h, ".local/state/chameleon/first-wallpaper"), /chameleon-ember\.jpg$/)
    assert.ok(existsSync(join(h, "Pictures/Wallpapers/chameleon-tide.jpg")) && read(h, own).includes("starter.py first"))

    // again: nothing is added twice, and a key file changed by hand stays
    put(join(h, own), read(h, own) + "-- mine\n"); put(join(h, shell, "state/layout.json"), "{}")
    const before = [lua, own, unit, matugen].map(f => read(h, f))
    r = install(h, "--yes")
    assert.equal(r.code, 0, r.out); assert.match(r.out, /Already up to date/)
    assert.deepEqual([lua, own, unit, matugen].map(f => read(h, f)), before)
    assert.equal(read(h, join(shell, "state/layout.json")), "{}", "the starting look is only for a new download")

    // an update, with settings and an edit of the user's own in another file
    put(join(h, shell, "state/theme.json"), "{}"); put(join(h, shell, "modules/a.qml"), "// a, mine\n")
    put(join(origin, "shell.qml"), "// shell 2\n"); commit("two")
    r = install(h, "--all")
    assert.equal(r.code, 0, r.out); assert.match(r.out, /Updated: 1 new/)
    assert.equal(read(h, join(shell, "shell.qml")), "// shell 2\n")
    assert.equal(read(h, join(shell, "modules/a.qml")), "// a, mine\n"); assert.equal(read(h, join(shell, "state/theme.json")), "{}")
    for (const x of ["subject", "viewer", "milkdrop setup"]) assert.ok(read(h, "log").includes(x + "\n"), x)

    const log = read(h, "log").match(/^(subject|viewer|milkdrop)/gm).length
    assert.equal(install(h).code, 1); assert.equal(install(h, "--yes").code, 0)
    assert.equal(read(h, "log").match(/^(subject|viewer|milkdrop)/gm).length, log, "an update does not fetch an extra the user took away")

    // an update that would touch that edit is left out, and said
    put(join(origin, "modules/a.qml"), "// a 3\n"); commit("three")
    r = install(h, "--yes")
    assert.equal(r.code, 0, r.out); assert.match(r.out, /was not updated: your copy has changes/)
    assert.equal(read(h, join(shell, "modules/a.qml")), "// a, mine\n")

    r = install(h, "remove")
    assert.equal(r.code, 0, r.out)
    assert.equal(read(h, lua), config); assert.ok(!existsSync(join(h, unit))); assert.doesNotMatch(read(h, matugen), /chameleon/i)
    assert.ok(existsSync(join(h, shell, "state/theme.json")), "removing keeps the settings")
}
{   // a computer set up by hand
    const h = home("own"), files = {
        [lua]: 'hl.bind("SUPER + S", hl.dsp.exec_cmd("qs ipc -p ~/.config/quickshell/chameleon call chameleon capture region"))\n',
        [unit]: "[Service]\nExecStart=/usr/bin/quickshell -n -p %h/.config/quickshell/chameleon\n",
        [matugen]: '[templates.chameleon]\ninput_path = "a"\noutput_path = "b"\n' }
    for (const f in files) put(join(h, f), files[f])
    mkdirSync(join(h, ".config/quickshell"), { recursive: true }); sh("git", ["clone", "-q", origin, join(h, shell)])
    for (const args of [["--yes"], ["remove"]]) {
        const r = install(h, ...args)
        assert.equal(r.code, 0, r.out)
        for (const f in files) assert.equal(read(h, f), files[f], f + " after " + args)
    }
    assert.ok(!existsSync(join(h, own)) && !existsSync(join(h, shell, "state")) && !existsSync(join(h, ".local/state/chameleon/first-wallpaper")))
    sh("git", ["-C", join(h, shell), "checkout", "-qb", "mine"])
    assert.match(install(h, "--yes").out, /it is on mine, not on main/)
}
{   // things it must refuse
    const h = home("other"); put(join(h, shell, "notes.txt"), "x")
    let r = install(h, "--yes")
    assert.equal(r.code, 1); assert.match(r.out, /not a copy of Chameleon Shell/)
    const c = home("conf"); put(join(c, ".config/hypr/hyprland.conf"), "$mod = SUPER\n")
    r = install(c, "--yes")
    assert.equal(r.code, 0, r.out); assert.match(r.out, /does not start with Hyprland yet.*hyprland\.conf/); assert.ok(!existsSync(join(c, lua)))
    const b = home("broken"); put(join(b, lua), "\n"); put(join(b, matugen), "[templates\n")
    r = install(b, "--yes")
    assert.equal(r.code, 0, r.out); assert.match(r.out, /colours from the wallpaper are not set up/); assert.equal(read(b, matugen), "[templates\n")
}
console.log("install-check: ok")
