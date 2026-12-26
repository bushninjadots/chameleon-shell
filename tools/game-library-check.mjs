#!/usr/bin/env node
// game-library-check — tools/games.py against made-up Steam, Heroic, Lutris, Faugus, Anker Launcher and folder libraries in a throwaway home:
// what is found, what is left out, starting, following and stopping a game; and the list logic (services/games/LibraryRules.js).
// Run: node tools/game-library-check.mjs
import assert from "node:assert/strict"
import { spawn, spawnSync } from "node:child_process"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const py = fileURLToPath(new URL("games.py", import.meta.url))
const home = mkdtempSync(join(tmpdir(), "games-")), bin = join(home, "bin"), log = join(home, "log")
const env = { ...process.env, HOME: home, PATH: bin + ":" + process.env.PATH }
for (const k of ["XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR"]) delete env[k]
const put = (p, body = "x") => { const f = join(home, p); mkdirSync(dirname(f), { recursive: true }); writeFileSync(f, body); return f }
const exe = (f, body) => { mkdirSync(dirname(f), { recursive: true }); writeFileSync(f, "#!/usr/bin/env bash\n" + body + "\n"); chmodSync(f, 0o755) }
const run = (...a) => spawnSync("python3", ["-I", py, ...a], { env, encoding: "utf8" })
const list = (...a) => { const r = run("list", ...a); assert.equal(r.status, 0, r.stderr); return JSON.parse(r.stdout) }
const wait = ms => new Promise(r => setTimeout(r, ms))
const gone = pid => { try { return / Z /.test(readFileSync(`/proc/${pid}/stat`, "utf8")) } catch { return true } }
const kids = []

try {
    // ── nothing installed ──
    assert.deepEqual(list().games, [])

    // ── Steam: two libraries, a tool, a game that updates, an unfinished one, a program added by hand ──
    const S = ".local/share/Steam", U = S + "/userdata/77", man = (id, name, more = "") => `"AppState"\n{\n "appid" "${id}"\n "name" "${name}"\n "installdir" "dir${id}"\n ${more}\n}`
    put(S + "/steamapps/libraryfolders.vdf", `"libraryfolders" { "0" { "path" "${home}/${S}" } "1" { "path" "${home}/disk" } }`)
    put(S + "/steamapps/appmanifest_10.acf", man(10, 'Old \\"Art\\" Game', '"StateFlags" "4" "BytesToDownload" "5" "BytesDownloaded" "5"'))
    put("disk/steamapps/appmanifest_20.acf", man(20, "New Art Game", '"StateFlags" "1030" "BytesToDownload" "100" "BytesDownloaded" "64"'))
    put("disk/steamapps/appmanifest_30.acf", man(30, "Half There", '"StateFlags" "1026" "BytesToDownload" "100" "BytesDownloaded" "10"'))
    put(S + "/steamapps/appmanifest_1.acf", man(1, "Proton 9.0", '"StateFlags" "4"'))
    put(S + "/steamapps/appmanifest_2.acf", "broken {{{")
    put(S + "/appcache/librarycache/10_library_600x900.jpg"); put(S + "/appcache/librarycache/10_library_hero.jpg")
    put(S + "/appcache/librarycache/20/aa/library_600x900.jpg"); put(S + "/appcache/librarycache/20/library_hero.jpg")
    put(U + "/config/localconfig.vdf", `"UserLocalConfigStore" { "Software" { "Valve" { "Steam" { "apps" { "10" { "LastPlayed" "1700000000" "Playtime" "90" } "20" { "LastPlayed" "1800000000" } } } } } }`)
    put(U + "/760/remote/10/screenshots/20240101_1.jpg"); put(U + "/760/remote/10/screenshots/20250101_1.jpg"); put(U + "/760/remote/10/screenshots/thumbnails/no.jpg")
    const s = (k, v) => Buffer.concat([Buffer.from("\x01" + k + "\0" + v + "\0")]), i = (k, v) => { const b = Buffer.alloc(4); b.writeUInt32LE(v); return Buffer.concat([Buffer.from("\x02" + k + "\0"), b]) }, end = Buffer.from([8])
    put(U + "/config/shortcuts.vdf", Buffer.concat([Buffer.from("\0shortcuts\0\0" + "0\0", "latin1"), i("appid", 3000000001), s("AppName", "Added By Hand"), s("Exe", `"${home}/Games/Added By Hand/added.exe"`), i("LastPlayTime", 5), end, end, end]))
    put(U + "/config/grid/3000000001p.png")
    // ── Heroic, Lutris, Faugus ──
    put(".config/heroic/store_cache/legendary_library.json", JSON.stringify({ library: [{ app_name: "Fern", title: "Epic One", is_installed: true, install: { install_path: home + "/Games/Heroic/Epic One" } }, { app_name: "No", title: "Not installed", is_installed: false }, { app_name: "--bad arg", title: "Odd", is_installed: true }] }))
    put(".config/heroic/gog_store/installed.json", JSON.stringify({ installed: [{ appName: "123", install_path: home + "/Games/Gog One", is_dlc: false }] }))
    put(".config/heroic/store/timestamp.json", JSON.stringify({ Fern: { lastPlayed: "2025-01-01T00:00:00.000Z", totalPlayed: 60 } }))
    put(".config/heroic/icons/Fern.png"); put("Games/Gog One/gog.exe"); put("Games/Heroic/Epic One/epic.exe")
    put("mk.py", "import sqlite3,sys\nc=sqlite3.connect(sys.argv[1])\nc.execute('create table games(id integer, name text, slug text, directory text, playtime real, installed integer, runner text, lastplayed integer)')\nc.executemany('insert into games values(?,?,?,?,?,?,?,?)',[(1,'Lutris One','lutris-one','',1.5,1,'wine',99),(2,'Gone','gone','',0,0,'wine',0),(3,'From Steam','x','',0,1,'steam',0)])\nc.commit()")
    put(".local/share/lutris/coverart/lutris-one.jpg")
    assert.equal(spawnSync("python3", ["-I", join(home, "mk.py"), join(home, ".local/share/lutris/pga.db")]).status, 0)
    put(".local/share/faugus-launcher/games.json", JSON.stringify([{ gameid: "fa", title: "Faugus One", path: home + "/x/fa.exe", playtime: 30 }, { gameid: "hid", title: "Hidden", hidden: true }]))
    // ── folders of games ──
    put("Games/Added By Hand/added.exe")                                                        // Steam already has it
    put("Anker Games/Star_Harbour-AnkerGames/Star Harbour/StarHarbour.exe"); put("Anker Games/Star_Harbour-AnkerGames/Star Harbour/unins000.exe")
    put("Anker Games/Star_Harbour-AnkerGames/Star Harbour/StarHarbour_Data/x"); put("Anker Games/Star_Harbour-AnkerGames/Star Harbour/UnityCrashHandler64.exe")
    put("Anker Games/Observer v1.2/Observer.exe"); put("Anker Games/Observer v1.2/other.exe"); put("Anker Games/Observer v1.2/cover.jpg")
    put("Anker Games/Unreal Thing/UnrealThing.exe"); put("Anker Games/Unreal Thing/UnrealThing/Binaries/Win64/UnrealThing-Win64-Shipping.exe")
    put("Anker Games/just pictures/a.jpg"); put("Anker Games/prefix one/drive_c/x.exe")
    put("Downloads/Lone Game-AnkerGames/lone.exe"); put("Downloads/anker charger manual/setup.exe")
    put("elsewhere/My Folder/Native Game/start.sh", "#!/usr/bin/env bash\nexec -a native ./engine\n")

    const first = list("--folder", join(home, "elsewhere/My Folder")), by = Object.fromEntries(first.games.map(g => [g.name, g]))
    assert.deepEqual(Object.keys(by).sort(), ["Added By Hand", "Epic One", "Faugus One", "Gog One", "Half There", "Lone Game", "Lutris One", "Native Game", "New Art Game", "Observer", 'Old "Art" Game', "Star Harbour", "Unreal Thing"].sort())
    assert.equal(first.games.length, Object.keys(by).length, "no game twice")
    assert.equal(first.games[0].name, "New Art Game", "last played first")
    const old = by['Old "Art" Game']
    assert.ok(old.cover.endsWith("10_library_600x900.jpg") && old.hero && old.secs === 5400 && old.progress === -1 && old.installed)
    assert.deepEqual(old.shots.map(p => p.split("/").pop()), ["20250101_1.jpg", "20240101_1.jpg"])
    assert.ok(by["New Art Game"].cover.endsWith("20/aa/library_600x900.jpg") && by["New Art Game"].progress === 0.64 && by["New Art Game"].installed)
    assert.equal(by["Half There"].installed, false)
    assert.deepEqual(by["Added By Hand"].start, ["steam", "steam://rungameid/" + ((3000000001n << 32n) | 0x02000000n)])
    assert.ok(by["Added By Hand"].cover.endsWith("3000000001p.png"))
    assert.deepEqual(by["Epic One"].start, ["heroic", "heroic://launch/legendary/Fern"])
    assert.equal(by["Epic One"].last, 1735689600); assert.equal(by["Epic One"].secs, 3600)
    assert.equal(by["Lutris One"].secs, 5400); assert.ok(by["Lutris One"].cover)
    assert.equal(by["Star Harbour"].program, "Star Harbour/StarHarbour.exe"); assert.equal(by["Star Harbour"].programs.length, 1)
    assert.equal(by["Observer"].program, "Observer.exe", "'server' in a game's own name is fine"); assert.ok(by["Observer"].cover.endsWith("cover.jpg"))
    assert.equal(by["Unreal Thing"].program, "UnrealThing.exe")
    assert.ok(first.folders.includes(join(home, "Anker Games")) && !first.folders.includes(join(home, "Downloads/Lone Game-AnkerGames")))
    assert.deepEqual(JSON.parse(run("cached").stdout), first)
    // an update that only waits (or is paused) is not a download that runs
    for (const [flags, on] of [[6, false], [1542, false], [1030, true], [1538, false], [1026, true]]) {
        put("disk/steamapps/appmanifest_20.acf", man(20, "New Art Game", `"StateFlags" "${flags}" "BytesToDownload" "100" "BytesDownloaded" "64"`))
        assert.equal(list().games.find(g => g.name === "New Art Game").progress, on ? 0.64 : -1, "Steam state " + flags)
    }
    put("disk/steamapps/appmanifest_20.acf", man(20, "New Art Game", '"StateFlags" "1030" "BytesToDownload" "100" "BytesDownloaded" "64"'))

    // ── Anker Launcher: its folder one level down; through the launcher when it is there, as plain folders when it is not ──
    const A = "games/AnkerGames/Games", AC = ".config/net.ankergames.launcher", ours = l => l.games.filter(g => g.dir.startsWith(join(home, "games"))).map(g => g.source + " " + g.name).sort()
    put(A + "/Deep One-7/Deep One/DeepOne.exe"); put(A + "/Hand Made/linux/hand.x86_64"); put(A + "/Prefixes/7/drive_c/x.exe"); put(A + "/.anker-previous-1/files/old.exe")
    const made = { game_id: 7, title: "Deep: One", root: join(home, A, "Deep One-7"), uninstalling: false, last_played_at: 1600000000, playtime_minutes: 3, source: { source: { steam_app_id: "555" } } }
    put(AC + "/library.json", JSON.stringify({ games: { 7: made, 8: { ...made, game_id: 8, title: "Removed", root: join(home, "gone") }, 9: { ...made, game_id: 9, title: "Leaving", uninstalling: true }, 10: null } }))
    put(AC + "/custom_games.json", JSON.stringify({ games: { 4503599627370497: { id: 4503599627370497, title: "Hand Made", program: join(home, A, "Hand Made/linux/hand.x86_64"), art: "h.png" } } }))
    put(".cache/net.ankergames.launcher/artwork/555-portrait-ab.jpg"); put(".cache/net.ankergames.launcher/artwork/555-hero-ab.jpg"); put(".local/share/net.ankergames.launcher/custom-art/h.png")
    assert.deepEqual(ours(list()), ["Folder Deep One-7", "Folder Hand Made"])
    exe(join(home, "my apps/AnkerLauncher-1.AppImage"), `echo "anker $*" >> "${log}"`); exe(join(home, "my apps/.AnkerLauncher-update-recovery-x.AppImage"), "exit 1")
    for (const f of ["AnkerLauncher-1", ".AnkerLauncher-update-recovery-x"]) put(`.local/share/applications/${f}.desktop`, `[Desktop Entry]\nExec="${home}/my apps/${f}.AppImage" %U\n`)
    const withAnker = list(), deep = withAnker.games.find(g => g.id === "anker:7")
    assert.deepEqual(ours(withAnker), ["Anker Deep: One", "Anker Hand Made"], "each once, nothing removed or leaving")
    assert.ok(deep.cover.endsWith("555-portrait-ab.jpg") && deep.hero.endsWith("555-hero-ab.jpg") && deep.secs === 180 && deep.last === 1600000000)
    assert.ok(withAnker.games.find(g => g.id === "anker:4503599627370497").cover.endsWith("h.png"))
    assert.equal(run("start", "anker:7").status, 0)
    for (let n = 0; n < 30 && !(existsSync(log) && readFileSync(log, "utf8").includes("anker")); n++) await wait(100)
    assert.ok(readFileSync(log, "utf8").includes("anker --launch-game=7\n"))
    list("--folder", join(home, "elsewhere/My Folder"))

    // another program of the same game
    const obs = by["Observer"].id
    assert.equal(run("program", obs).status, 0)
    assert.equal(list().games.find(g => g.id === obs).program, "other.exe")
    run("program", obs); list("--folder", join(home, "elsewhere/My Folder"))

    // ── start: says why it can't, passes names as they are ──
    const only = { ...env, PATH: "/usr/bin:/bin" }
    if (!["wine", "umu-run"].some(p => existsSync("/usr/bin/" + p))) {
        const r = spawnSync("python3", ["-I", py, "start", obs], { env: only, encoding: "utf8" })
        assert.equal(r.status, 3); assert.match(r.stderr, /umu-launcher or Wine/)
    }
    assert.match(run("start", "nope").stderr, /no longer in the list/)
    exe(join(bin, "wine"), `echo "wine|$PWD|$1" >> "${log}"; exec -a "$1" sleep 60`)
    exe(join(bin, "steam"), `echo "steam $*" >> "${log}"`)
    assert.equal(run("start", "steam:10").status, 0)
    const w = spawn("python3", ["-I", py, "watch", by["Star Harbour"].id], { env }); kids.push(w)
    let out = ""; w.stdout.on("data", d => out += d)
    const said = () => out.trim().split("\n").filter(Boolean).map(l => JSON.parse(l))
    await wait(600)
    assert.equal(said().at(-1).id, "", "nothing runs yet")
    assert.equal(run("start", by["Star Harbour"].id).status, 0)
    for (let n = 0; n < 40 && !said().at(-1).id; n++) await wait(150)
    const now = said().at(-1)
    assert.equal(now.id, by["Star Harbour"].id); assert.equal(now.pids.length, 1); assert.ok(Math.abs(now.since - Date.now() / 1000) < 10)
    const lines = readFileSync(log, "utf8")
    assert.ok(lines.includes("steam steam://rungameid/10\n"))
    assert.ok(lines.includes(`wine|${home}/Anker Games/Star_Harbour-AnkerGames/Star Harbour|${home}/Anker Games/Star_Harbour-AnkerGames/Star Harbour/StarHarbour.exe`))
    assert.equal(list().games[0].name, "New Art Game")   // its last time lies in the future here
    assert.ok(list().games.find(g => g.name === "Star Harbour").last > Date.now() / 1000 - 30, "played just now")
    // stop ends that game and nothing else
    run("stop", by["Observer"].id); assert.ok(!gone(now.pids[0]))
    run("stop", now.id); await wait(200)
    assert.ok(gone(now.pids[0]))
    for (let n = 0; n < 50 && said().at(-1).id; n++) await wait(150)
    assert.equal(said().at(-1).id, "")

    // Steam's own way of starting: everything below the "reaper" belongs to the game
    list()
    exe(join(home, "reaper"), `sleep 60 & sleep 60`)
    const re = spawn(join(home, "reaper"), ["SteamLaunch", "AppId=10", "--"], { env, detached: true }); kids.push(re)
    const w2 = spawn("python3", ["-I", py, "watch"], { env }); kids.push(w2)
    let two = ""; w2.stdout.on("data", d => two += d)
    for (let n = 0; n < 30 && !two; n++) await wait(150)
    const st = JSON.parse(two.split("\n")[0])
    process.kill(-re.pid)
    assert.equal(st.id, "steam:10"); assert.ok(st.pids.length >= 3, two)
} finally {
    for (const k of kids) try { k.kill("SIGKILL") } catch { }
    rmSync(home, { recursive: true, force: true })
}
console.log("game library: ok")

// ── the lists, the words, the gamepad's place ──
const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = src => { const c = vm.createContext({}); vm.runInContext(src.replace(/^\.(pragma|import).*$/gm, ""), c); return c }
const L = load(read("services/games/LibraryRules.js")), H = load(read("services/state/StateHelpers.js")), V = load(validatorSource())
const names = a => Array.from(a, g => g.name), g = (id, name, last = 0) => ({ id, name, last, source: "Steam" })
const all = L.merge([g("steam:1", "Star Harbour", 50), g("steam:2", "Low Tide", 90), { id: 3 }, null],
    [{ id: "stk", name: "SuperTuxKart", entry: { execString: "supertuxkart" } }, { id: "s", name: "Low tide", entry: {} }, { id: "x", name: "Other", entry: { execString: "steam steam://rungameid/9" } }], { "app:stk": { last: 70 } })
assert.deepEqual(names(all), ["Low Tide", "SuperTuxKart", "Star Harbour"], "one entry per game, last played first")
assert.deepEqual(names(L.shown(all, "recent", "sh", [])), ["Star Harbour"], "first letters")
assert.deepEqual(names(L.shown(all, "pinned", "t", [])), ["Low Tide", "SuperTuxKart", "Star Harbour"], "a search looks everywhere, word starts first")
assert.deepEqual(names(L.shown(all, "pinned", "", ["steam:1", "gone"])), ["Star Harbour"])
assert.deepEqual(names(L.shown(all, "all", "", [])), ["Low Tide", "Star Harbour", "SuperTuxKart"])
const day = 86400, now = 1.8e9
assert.deepEqual([0, now - 5, now - day, now - 3 * day, now - 30 * day].map(t => L.ago(t, now)), ["Not played yet", "Played today", "Played yesterday", "Played 3 days ago", "Played 4 weeks ago"])
assert.deepEqual([0, 120, 7300].map(L.total), ["", "2 min in total", "2 h in total"]); assert.deepEqual([59, 60, 3725].map(L.clock), ["0 min", "1 min", "1:02 h"])
const wins = [{ address: "0x1", class: "kitty", pid: 5 }, { address: "0x2", class: "steam_app_10", pid: 9 }, { address: "0x3", class: "game.exe", pid: 7 }]
assert.equal(L.windowsOf({ id: "folder:/a", pids: [7] }, wins, () => false)[0].address, "0x3")
assert.equal(L.windowsOf({ id: "steam:10", pids: [1] }, wins, () => false)[0].address, "0x2")
assert.equal(L.windowsOf({ id: "folder:/a", pids: [1] }, wins, () => false).length, 0, "never somebody else's window")

const bar = o => ({ bars: { top: { left: ["workspaces"], center: ["bento", "clock"], right: ["net"], ...o } } })
const placed = o => { const l = bar(o); return [H.putGamesOnBar(l), l.bars.top] }
assert.deepEqual(placed({})[1].center, ["bento", "clock", "games"])
assert.equal(placed({ right: ["games"] })[0], false, "already there")
assert.deepEqual(placed({ center: [], notches: [{ modules: ["clock", "net"] }] })[1].notches[0].modules, ["clock", "games", "net"])
assert.deepEqual(placed({ prism: { enabled: true, faces: [{ keys: ["clock"] }] } })[1].prism.faces[0].keys, ["clock", "games"])
assert.deepEqual(placed({ center: [] })[1].right, ["games", "net"])
const off = bar({ center: ["clock", "games"] }); assert.ok(H.takeGamesOffBar(off)); assert.deepEqual(off.bars.top.center, ["clock"])
for (const [k, v, ok] of [["games.pins", ["steam:1"], 1], ["games.pins", [""], 0], ["games.folders", ["/mnt/x y", "~/Games"], 1], ["games.folders", ["x"], 0], ["games.folders", ["/a\nb"], 0], ["games.placed", true, 1], ["games.placed", 1, 0]])
    assert.equal(V.checkValue("layout", k, v) === "", !!ok, k + JSON.stringify(v))
console.log("game lists: ok")
// changing looks: kept, remembered through a look without a bar for it, and not brought back once taken off
const step = (cur, next) => { const n = { games: { ...(cur.games || {}) }, ...next }; H.carryGames(n, cur); return n }
const bare = { bars: { top: { enabled: false, left: [], center: ["clock"], right: [] }, left: { enabled: true, top: [], center: [], bottom: [] } } }
const a = step({ games: {}, ...bar({ center: ["clock", "games"] }) }, bar({})), b = step(a, structuredClone(bare)), c = step(b, bar({}))
assert.ok(H.gamesOnBar(a) && !H.gamesOnBar(b) && b.games.away === true && H.gamesOnBar(c) && c.games.away === undefined)
assert.ok(!H.gamesOnBar(step({ games: {}, ...bar({}) }, bar({}))))
