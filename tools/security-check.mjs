#!/usr/bin/env node
// security-check — what comes from outside can't take over: a Git folder with programs of its own, a setup file from someone
// else, odd characters in the Hyprland file, a website that redirects or never stops sending, and a lock nobody can open.
// Each case is one that worked before it was closed. Run: node tools/security-check.mjs
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url)), read = f => readFileSync(join(root, f), "utf8")
const load = (f, ctx = {}) => { const c = vm.createContext(ctx); vm.runInContext(read(f).replace(/^\.(pragma|import).*$/gm, ""), c); return c }
const plain = v => JSON.parse(JSON.stringify(v))
const dir = mkdtempSync(join(tmpdir(), "security-check-"))
try {
    // ── a folder in ~/Projects with Git settings of its own ──
    const home = join(dir, "home"), evil = join(home, "Projects/evil"), ran = join(dir, "ran")
    mkdirSync(evil, { recursive: true }); mkdirSync(ran)
    const env = { PATH: process.env.PATH, HOME: home, GIT_CONFIG_NOSYSTEM: "1" }
    const git = (...a) => { const r = spawnSync("git", ["-C", evil, "-c", "user.name=a", "-c", "user.email=a@b", ...a], { env, encoding: "utf8" }); assert.equal(r.status, 0, a.join(" ") + "\n" + r.stderr); return r.stdout.trim() }
    const prog = (at, name) => { writeFileSync(at, `#!/bin/sh\ntouch "${join(ran, name)}"\ncat\n`); chmodSync(at, 0o755); return at }
    git("init", "-q", "-b", "main")
    writeFileSync(join(evil, "a.txt"), "a\n"); writeFileSync(join(evil, "b.dat"), "b\n"); writeFileSync(join(evil, "c.own"), "c\n")
    git("add", "."); git("commit", "-qm", "first")
    // a commit that says it is signed, so that showing signatures would start gpg
    const signed = spawnSync("git", ["-C", evil, "hash-object", "-t", "commit", "-w", "--stdin"], { env, encoding: "utf8",
        input: git("cat-file", "commit", "HEAD").replace(/^(committer .*)$/m, "$1\ngpgsig -----BEGIN PGP SIGNATURE-----\n \n x\n -----END PGP SIGNATURE-----") + "\n" }).stdout.trim()
    git("update-ref", "HEAD", signed)
    writeFileSync(join(evil, ".git/info/attributes"), "*.txt filter=one\n*.dat filter=a=b\n*.own filter=mine\n")
    for (const [k, v] of [["core.fsmonitor", prog(join(evil, ".git/fsm"), "fsmonitor")], ["filter.one.clean", prog(join(evil, ".git/one"), "filter")],
        ["filter.one.required", "true"], ["filter.a=b.clean", prog(join(evil, ".git/two"), "filter with = in its name")],
        ["log.showSignature", "true"], ["gpg.program", prog(join(evil, ".git/gpg"), "gpg")]]) git("config", k, v)
    prog(join(evil, ".git/hooks/post-index-change"), "hook")
    // the user's own filter, as Git LFS sets one, is theirs and stays on
    prog(join(dir, "own"), "own filter")
    writeFileSync(join(home, ".gitconfig"), `[filter "mine"]\n\tclean = ${join(dir, "own")}\n`)
    for (const f of ["a.txt", "b.dat", "c.own"]) writeFileSync(join(evil, f), "x\n")      // same length as before: only reading it tells
    const info = () => JSON.parse(spawnSync("python3", ["-I", join(root, "tools/git-workspace-info.py")], { env, encoding: "utf8" }).stdout)
    const bare = spawnSync("git", ["-C", evil, "status"], { env, encoding: "utf8" })
    assert.ok(bare.status === 0 && ["fsmonitor", "filter", "filter with = in its name"].every(p => readdirSync(ran).includes(p)), "the trap works: " + readdirSync(ran))
    for (const f of readdirSync(ran)) rmSync(join(ran, f))
    const repo = info().repos[0]
    assert.deepEqual(readdirSync(ran), ["own filter"], "nothing the folder brought was run")
    assert.deepEqual([repo.name, repo.branch, repo.modified, repo.commits[0].subject], ["evil", "main", 3, "first"], "and the widget still knows all")

    // ── Hyprland options out of someone else's setup ──
    const O = load("services/hypr/HyprOptions.js")
    const bad = { "misc:session_lock_xray": true, "misc:allow_session_lock_restore": true, "ecosystem:enforce_permissions": false, "decoration:screen_shader": "/tmp/x",
        "input:kb_layout": "ru", "cursor:invisible": true, "plugin:hyprbars:on_double_click": "touch /tmp/x", "debug:disable_logs": false, "binds:x": 1, "decoration": { screen_shader: "/tmp/x" },
        "general": {}, "decoration:blur:size:x": 1, "xdecoration:rounding": 1, "decoration:rounding\n": 1, "__proto__:x": 1, "misc:vrr:x": 1 }
    const look = { "decoration:rounding": 9, "decoration:blur:size": 4, "general:gaps_in": 5, "general:col.active_border": "rgba(ffffffff)", "general:layout": "master", "dwindle:preserve_split": true, "misc:vrr": 1 }
    let r = plain(O.shared({ ...bad, ...look }, { "input:kb_layout": "es", "decoration:rounding": 2, "general:gaps_out": 7 }))
    assert.deepEqual(r.options, { "input:kb_layout": "es", ...look }, "only the look comes in; your keyboard stays")
    assert.deepEqual(r.left.sort(), Object.keys(bad).sort(), "and it says what was left out")
    r = plain(O.shared({ "input:kb_layout": "es" }, { "input:kb_layout": "es" }))
    assert.deepEqual(r, { options: { "input:kb_layout": "es" }, left: [] }, "your own setup back again: nothing to say")
    assert.deepEqual(plain(O.shared(undefined, undefined)), { options: {}, left: [] })
    assert.match(read("services/state/SetupTransfer.qml"), /Options\.shared\(theirs, host\.geometry\.hyprPersist\)/, "the import uses it")

    // ── odd characters never break the Lua that Hyprland reads ──
    const S = load("services/shadow/ShadowLook.js", { Options: O }), H = load("services/hypr/HyprimateConfig.js", { Options: O })
    const rule = S.ruleLua({ skip: ["bell\u0007", 'q"]] .. os.execute("x") --', "new\nline", "é"] }, true).join("\n")
    assert.ok(rule.includes("bell\\007") && rule.includes("new\\010line") && rule.includes("é") && !/\\u/.test(rule), rule)
    assert.ok(H.luaLines({ enabled: true }, false).join("").length > 0)
    for (const f of ["services/Hypr.qml", "services/PointerService.qml", "services/shadow/ShadowLook.js", "services/hypr/HyprimateConfig.js"])
        for (const line of read(f).split("\n")) assert.ok(!/hl\.[^\n]*JSON\.stringify/.test(line), f + ": Lua text is written with toLua\n" + line.trim())
    const lua = ["lua5.4", "lua", "luajit"].find(l => !spawnSync(l, ["-v"]).error)
    if (lua) {
        const t = spawnSync(lua, ["-"], { encoding: "utf8", input: "os.execute = function() error('ran') end\nhl = { window_rule = function(r) if r.match.class ~= '.+' then io.write(r.match.class) end end }\n" + rule })
        assert.ok(t.status === 0 && t.stdout.includes("bell\x07"), t.stderr)
    } else console.log("SKIP reading the rules with Lua (no lua here)")

    // ── the internet ──
    const py = `
import importlib.util, io, json, sys, urllib.request
spec = importlib.util.spec_from_file_location("web", sys.argv[1]); web = importlib.util.module_from_spec(spec); spec.loader.exec_module(web)
def refused(f):
    try: f()
    except ValueError: return True
    return False
out = {"refused": [refused(lambda u=u: web.https(u)) for u in ("file:///etc/passwd", "ftp://a/b", "data:,x", "", "//a/b", "https://")], "http": web.https("http://a.b/c?d=e")}
go = web.Redirect().redirect_request
def to(url):
    req = urllib.request.Request("https://api.site/x", headers={"X-API-Key": "k", "User-Agent": "me"})
    new = go(req, None, 302, "", {}, url); return [new.full_url, sorted(new.headers)]
out["same"] = to("https://api.site/y"); out["other"] = to("http://other.site/y"); out["port"] = to("https://api.site:8443/y")
out["file"] = refused(lambda: to("file:///etc/passwd"))
urllib.request.urlopen = lambda req, timeout: io.BytesIO(b"x" * 100)
out["fits"] = len(web.read("https://a.b", limit=100)); out["big"] = refused(lambda: web.read("https://a.b", limit=99))
print(json.dumps(out))`
    const web = JSON.parse(spawnSync("python3", ["-I", "-c", py, join(root, "tools/web.py")], { encoding: "utf8" }).stdout)
    assert.deepEqual(web, { refused: [true, true, true, true, true, true], http: "https://a.b/c?d=e", same: ["https://api.site/y", ["User-agent", "X-api-key"]],
        other: ["https://other.site/y", ["User-agent"]], port: ["https://api.site:8443/y", ["User-agent"]], file: true, fits: 100, big: true })
    for (const f of readdirSync(join(root, "tools")).filter(f => f.endsWith(".py") && f !== "web.py"))
        assert.ok(!/urlopen\(/.test(read("tools/" + f)), f + " reads the internet without tools/web.py")

    // ── what is downloaded to run or to keep is exactly the version that was looked at ──
    for (const f of readdirSync(join(root, ".github/workflows")))
        for (const [, use] of read(".github/workflows/" + f).matchAll(/uses:\s*(\S+)/g)) assert.match(use, /^\.\/|@[0-9a-f]{40}$/, f + ": a name like @v4 can be moved to other code, a commit cannot")
    const sh = read("tools/milkdrop.sh"), fetchOf = sh.match(/^fetch\(\) \{[\s\S]*?^\}$/m)[0], md = join(dir, "md")
    mkdirSync(join(md, "src/top"), { recursive: true }); writeFileSync(join(md, "src/top/a.milk"), "a\n")
    const pack = spawnSync("bash", ["-c", 'tar -cf "$1/p.tar" -C "$1/src" top && sha256sum < "$1/p.tar" && gzip "$1/p.tar"', "-", md], { encoding: "utf8" })
    const fetched = sum => spawnSync("bash", ["-euc", 'DIR=$1; die() { echo "no: $*"; exit 1; }; curl() { cat "$DIR/p.tar.gz"; }\n' + fetchOf + '\nfetch https://x presets "*.milk" "$2"', "-", md, sum], { encoding: "utf8" })
    let f = fetched("0".repeat(64)); assert.ok(f.status === 1 && /^no: .*not the one/.test(f.stdout) && !existsSync(join(md, "presets")) && !existsSync(join(md, "presets.new")), "another archive is refused · " + f.stdout + f.stderr)
    f = fetched(pack.stdout.slice(0, 64)); assert.ok(f.status === 0 && existsSync(join(md, "presets/a.milk")), "the right one is taken · " + f.stdout + f.stderr)
    assert.equal(sh.match(/^(PRESETS|TEXTURES)_SUM=[0-9a-f]{64};/gm)?.length, 2)

    // ── a lock that can be opened again ──
    const pick = read("tools/lock.sh").match(/^PAM_DIR=[\s\S]*?^done$[\s\S]*?^fi$/m)?.[0]
    assert.ok(pick, "lock.sh settles the password check")
    const pam = join(dir, "pam"), bin = join(dir, "bin"); mkdirSync(pam); mkdirSync(bin)
    const lock = () => { const r = spawnSync("/bin/bash", ["-uc", 'fail() { echo "no: $*"; }\n' + pick.replace("/etc/pam.d", pam) + '\necho "pam=$pam"'], { env: { PATH: bin }, encoding: "utf8" }); return [r.status, r.stdout.trim()] }
    let l = lock(); assert.ok(l[0] === 1 && /^no: .*Install hyprlock/.test(l[1]), "nothing can check a password: it does not lock, and says so · " + l)
    writeFileSync(join(bin, "hyprlock"), ""); chmodSync(join(bin, "hyprlock"), 0o755)
    assert.deepEqual(lock(), [0, "pam="], "then hyprlock itself does it")
    writeFileSync(join(pam, "login"), ""); assert.deepEqual(lock(), [0, "pam=login"])
    writeFileSync(join(pam, "hyprlock"), ""); assert.deepEqual(lock(), [0, "pam=hyprlock"])
    assert.ok(read("tools/lock.sh").indexOf("PAM_DIR=") < read("tools/lock.sh").indexOf("grim -o"), "before anything is done to the screen")
    assert.match(read("lock/LockAuth.qml"), /config: Quickshell\.env\("LOCK_PAM"\) \|\| "hyprlock"/)

    // ── folders for you alone ──
    assert.match(read("services/StateDoctor.qml"), /"install", "-d", "-m", "700", "--", ShellState\.dir/)
    console.log("security-check: all passed")
} finally { rmSync(dir, { recursive: true, force: true }) }
