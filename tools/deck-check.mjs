#!/usr/bin/env node
// deck-check — cases for services/deck/DeckRank.js (Command Deck ranking, placeholders, usage) and for what
// tools/deck-scan.py lists and tools/deck-help.sh starts, in a throwaway home folder.
// Run: node tools/deck-check.mjs   (exit 1 on any failure)
import { spawnSync } from "node:child_process"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = readFileSync(fileURLToPath(new URL("../services/deck/DeckRank.js", import.meta.url)), "utf8")
const R = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(R, { rank, anchors, fill, invocation, runMode, bump, togglePin, frecency, score, tokensOf, sectLabel, tag, asideCount })", { R, Math, Object, String })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }

const items = [
    { id: "k.term", tab: "KEYS", group: "KEYS // APPS", name: "SUPER + RETURN", blurb: "Terminal", keys: ["SUPER + RETURN"] },
    { id: "k.shot", tab: "KEYS", group: "KEYS // TOOLS", name: "SUPER + S", blurb: "Screenshot region", keys: ["SUPER + S"] },
    { id: "git.log", tab: "COMMANDS", group: "GIT & GH", name: "git log --graph", blurb: "graph", run: "git log --graph -n <count>" },
    { id: "git.st", tab: "COMMANDS", group: "GIT & GH", name: "git status -sb", blurb: "short status", run: "git status -sb" },
    { id: "sys.btop", tab: "TOOLS", group: "SYSTEM", name: "btop", blurb: "Live CPU", run: "btop" },
    { id: "arch.yay", tab: "COMMANDS", group: "ARCH // UPD", name: "yay -Syu", blurb: "Upgrade", run: "yay -Syu" },
]
const now = 1_800_000_000

let rows = R.rank(items, "", "COMMANDS", {}, now)
check("empty query keeps the tab, groups in scan order", rows.map(r => r.item.id).join() === "git.log,git.st,arch.yay", rows.map(r => r.item.id))
check("anchors mark each group start", JSON.stringify(R.anchors(rows).map(a => a.index)) === "[0,2]", R.anchors(rows))

rows = R.rank(items, "", "COMMANDS", { pins: ["arch.yay"], use: { "git.st": [4, now - 86400] } }, now)
check("pins first, then frecent, then groups", rows.map(r => r.sect + ":" + r.item.id).join() === "PINNED:arch.yay,FRECENT:git.st,GIT & GH:git.log", rows.map(r => r.sect + ":" + r.item.id))

rows = R.rank(items, "git lo", "KEYS", {}, now)
check("query searches every tab, best first", rows[0] && rows[0].item.id === "git.log" && rows.length === 1, rows.map(r => r.item.id))
rows = R.rank(items, "super s", "TOOLS", {}, now)
check("keys match their combos", rows.length >= 1 && rows[0].item.id === "k.shot", rows.map(r => r.item.id))
rows = R.rank(items, "screenshot", "TOOLS", {}, now)
check("keys match their description", rows.length === 1 && rows[0].item.id === "k.shot", rows.map(r => r.item.id))
rows = R.rank(items, "zzzz", "TOOLS", {}, now)
check("no match → empty", rows.length === 0, rows)
rows = R.rank(items, "gst", "TOOLS", {}, now)
check("in-order letters match (gst → git status)", rows.some(r => r.item.id === "git.st"), rows.map(r => r.item.id))

rows = R.rank(items.concat([{ id: "k.out", tab: "KEYS", group: "KEYS // SYSTEM", name: "Log out (no confirmation)", keys: ["SUPER + M"] },
                             { id: "git.tui", tab: "TOOLS", group: "GIT & GH", name: "lazygit", run: "lazygit" }]), "git", "KEYS", {}, now)
check("strewn letters do not match (git ≠ 'Log out (no confirmation)')", !rows.some(r => r.item.id === "k.out"), rows.map(r => r.item.id))
check("a query keeps each group together", R.anchors(rows).length === new Set(rows.map(r => r.sect)).size, rows.map(r => r.sect))

check("fill replaces typed placeholders", R.fill("git log -n <count>", { count: "30" }) === "git log -n '30'", R.fill("git log -n <count>", { count: "30" }))
check("fill keeps untyped placeholders", R.fill("rg <pattern> <path>", { pattern: "x" }) === "rg 'x' <path>", R.fill("rg <pattern> <path>", { pattern: "x" }))

const filled = R.invocation("printf %s <file>.png <message> <file>", { file: "summer notes", message: "it's <fine>" })
check("command arguments remain separate from Fish source", filled.command === "printf %s $argv[1].png $argv[2] $argv[3]"
    && filled.args.join("|") === "summer notes|it's <fine>|summer notes" && filled.missing.length === 0, filled)
check("blank and inherited fields remain missing", R.invocation("run <file> <constructor>", { file: "  " }).missing.join(",") === "file,constructor", null)
check("background shortcut preserves modes for interactive tools and IPC", R.runMode({ tui: true }, true) === "tui"
    && R.runMode({ kind: "ipc" }, true) === "quiet" && R.runMode({}, true) === "bg", null)

const u1 = R.bump({}, "git.log", now), u2 = R.bump(u1, "git.log", now + 10)
check("bump counts and stamps", u2.use["git.log"][0] === 2 && u2.use["git.log"][1] === now + 10, u2)
check("bump does not mutate its input", u1.use["git.log"][0] === 1, u1)
check("togglePin adds then removes", R.togglePin(R.togglePin({}, "a"), "a").pins.length === 0 && R.togglePin({}, "a").pins[0] === "a", null)
check("frecency halves weekly", Math.abs(R.frecency([8, now - 7 * 86400], now) - 4) < 1e-9, R.frecency([8, now - 7 * 86400], now))

// what can run comes first; what cannot, and the shell's own scripts, stay out of the way
const mixed = [
    { id: "a.no", tab: "TOOLS", group: "Updates", name: "paru", run: "paru", installed: false },
    { id: "a.yes", tab: "TOOLS", group: "Updates", name: "yay", run: "yay", installed: true },
    { id: "t.x", tab: "TOOLS", group: "Own", name: "tools/yay-check.sh", run: "x", installed: true, aside: true },
    { id: "s.btop", tab: "TOOLS", group: "System", name: "btop", run: "btop", installed: true },
]
const ids = r => r.map(x => x.sect + ":" + x.item.id).join()
rows = R.rank(mixed, "", "TOOLS", {}, now)
check("not installed goes last, own scripts are left out", ids(rows) === "Updates:a.yes,System:s.btop,MISSING:a.no", ids(rows))
check("asideCount says how many were left out", R.asideCount(mixed, "TOOLS") === 1 && R.asideCount(mixed, "KEYS") === 0, null)
rows = R.rank(mixed, "", "TOOLS", { pins: ["t.x"], use: {} }, now)
check("a pinned own script is listed", rows[0].item.id === "t.x", ids(rows))
rows = R.rank(mixed, "", "TOOLS", { pins: [], use: { "a.no": [9, now] } }, now)
check("something not installed is never under OFTEN USED", rows[rows.length - 1].sect === "MISSING", ids(rows))
rows = R.rank(mixed, "ya", "KEYS", {}, now)
check("a search finds own scripts, after the rest", ids(rows) === "Updates:a.yes,Own:t.x", ids(rows))
rows = R.rank(mixed.concat([{ id: "n", tab: "TOOLS", group: "G", name: "paruse", run: "paruse", installed: true }]), "paru", "KEYS", {}, now)
check("a search puts what can run before a better match that cannot", ids(rows) === "G:n,MISSING:a.no", ids(rows))
check("IPC rows are not found by the part they all share", R.rank([{ id: "i", kind: "ipc", tab: "COMMANDS", group: "G", name: "Notes", run: "qs ipc -p ~/preview/shell call chameleon notes", installed: true }], "wall", "KEYS", {}, now).length === 0, null)
check("headings are plain words", R.sectLabel("FRECENT") === "OFTEN USED" && R.sectLabel("KEYS // APPS", false) === "APPS"
    && R.sectLabel("KEYS // APPS", true) === "KEYS · APPS", null)
check("row tags say what Enter leads to", [{ kind: "key" }, { kind: "ipc" }, { kind: "tui", tui: true }, { kind: "cmd" }, { kind: "cmd", placeholders: ["f"] }, { kind: "cmd", installed: false }]
    .map(R.tag).join("|") === "||WINDOW|TERMINAL|FILL IN|", null)

const root = fileURLToPath(new URL("..", import.meta.url)), home = mkdtempSync(join(tmpdir(), "deck-check-"))
try {
    const bin = join(home, ".local/bin"), fish = join(home, ".config/fish/functions"), ran = join(home, "ran")
    mkdirSync(bin, { recursive: true }); mkdirSync(fish, { recursive: true })
    const put = (dir, name, text) => { writeFileSync(join(dir, name), text); chmodSync(join(dir, name), 0o755) }
    put(bin, "backup", `#!/bin/sh\n# backup: copy the photos away\ntouch ${ran}\n`)
    put(bin, "silent", `#!/bin/sh\ntouch ${ran}\n`)
    put(bin, "helpful", `#!/bin/sh\n[ "$1" = --help ] && echo "usage: helpful"\n`)
    put(bin, "piptool", "#!/usr/bin/python3\nimport sys\nfrom piptool.cli import main\nif __name__ == '__main__':\n    sys.exit(main())\n")
    put(bin, "binary", "\x7fELF")
    put(bin, "hyprctl", `#!/bin/sh\necho '[{"modmask":64,"key":"Return","description":"Apps: Terminal"}]'\n`)
    writeFileSync(join(fish, "mkcd.fish"), "function mkcd --description 'Make a folder and go into it'\nend\n")
    const env = { HOME: home, PATH: bin + ":/usr/bin:/bin", LANG: "C.UTF-8" }
    const scan = spawnSync("python3", ["-I", join(root, "tools/deck-scan.py"), root], { env, encoding: "utf8" })
    const found = JSON.parse(scan.stdout || "[]"), by = id => found.find(i => i.id === id) || {}
    check("a script is described by its first comment", by("bin.backup").blurb === "Copy the photos away", by("bin.backup"))
    check("your scripts are kept apart from installed programs", by("bin.backup").group === "Your scripts"
        && by("bin.piptool").group !== "Your scripts" && by("bin.binary").group !== "Your scripts", [by("bin.piptool"), by("bin.binary")])
    check("a fish function shows its description", by("fn.mkcd").blurb === "Make a folder and go into it", by("fn.mkcd"))
    check("the shell's own scripts are marked aside", by("tools.deck-check.mjs").aside === true || found.filter(i => i.id.startsWith("tools.")).every(i => i.aside), null)
    check("Return is ENTER however the config spells it", (by("key.apps-terminal").keys || [])[0] === "SUPER+ENTER", by("key.apps-terminal"))
    check("every row has a plain group name", found.every(i => i.kind === "key" || !i.group.includes("//")), found.map(i => i.group))
    check("ids are unique", new Set(found.map(i => i.id)).size === found.length, null)
    const help = (n, how) => spawnSync(join(root, "tools/deck-help.sh"), [n, how], { env, encoding: "utf8" }).stdout
    check("a script's comment is its help", help("backup", "peek").includes("copy the photos"), help("backup", "peek"))
    check("a script that knows --help is asked only on request", help("helpful", "peek") === "" && help("helpful", "ask").includes("usage"), help("helpful", "ask"))
    help("silent", "auto"); help("silent", "peek")
    check("no script is started to look for help", help("silent", "ask").includes("did not start it") && help("backup", "ask") !== "" && !existsSync(ran), help("silent", "ask"))
} finally { rmSync(home, { recursive: true, force: true }) }

// a field of the row being left must not take the keyboard from the search (phIndex and fillIndex are both -1 then)
check("a field is active only when it is one of the row's fields", readFileSync(join(root, "modules/deck/DeckInspector.qml"), "utf8").includes("active: phIndex >= 0 &&"), null)

console.log(fails ? `\n${fails} failing` : "\nall cases pass")
process.exit(fails ? 1 : 0)
