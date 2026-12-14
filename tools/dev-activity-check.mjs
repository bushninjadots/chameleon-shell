#!/usr/bin/env node
// dev-activity-check — tests for the coding/system activity backend:
//   services/activity/ActivityHeatmapMath.js (node:vm, pragma stripped), the pure parts of the three Python tools
//   (fixtures, no network), the tools' real output (gh login, repo discovery, boot log) and the R1–R6 contract on
//   services/GitActivityService.qml + services/SystemActivityService.qml. Exit code = number of failures.
//   node tools/dev-activity-check.mjs [--offline]   (--offline skips the real gh call)
import { readFileSync } from "node:fs"
import { execFileSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const offline = process.argv.includes("--offline")
let fails = 0, total = 0
const ok = (name, cond, got) => { total++; if (!cond) { fails++; console.log("FAIL " + name + (got === undefined ? "" : " got=" + JSON.stringify(got))) } }

// ── ActivityHeatmapMath.js ───────────────────────────────────────────────────────────────────────
const src = readFileSync(root + "services/activity/ActivityHeatmapMath.js", "utf8").replace(/^\.pragma library\s*$/m, "")
const M = {}
vm.runInNewContext(src + "\n;Object.assign(M, {dateKey, buildGrid, levelForCount, computeStreaks, mergeSystemDays, formatMinutes})", { M })

const wed = new Date(2026, 11, 16)                  // Wednesday 16 Dec 2026
ok("dateKey", M.dateKey(new Date(2026, 0, 5)) === "2026-01-05", M.dateKey(new Date(2026, 0, 5)))
const g = M.buildGrid({ "2026-12-16": 3, "2026-12-13": { count: 2 } }, 20, wed)
ok("grid size", g.length === 140, g.length)
ok("grid starts Sunday", new Date(g[0].date + "T12:00").getDay() === 0, g[0].date)
ok("grid ends Saturday of the week", g[139].date === "2026-12-19", g[139].date)
ok("grid values", g.find(c => c.date === "2026-12-16").value === 3 && g.find(c => c.date === "2026-12-13").value === 2)
ok("grid future", g.find(c => c.date === "2026-12-17").future === true && g.find(c => c.date === "2026-12-16").future === false)
ok("level 0", M.levelForCount(0, 10) === 0 && M.levelForCount(5, 0) === 0)
ok("level bounds", M.levelForCount(1, 100) === 1 && M.levelForCount(100, 100) === 4 && M.levelForCount(500, 100) === 4)
ok("level mid", M.levelForCount(50, 100) === 2, M.levelForCount(50, 100))
const s = M.computeStreaks([{ count: 1 }, { count: 1 }, { count: 1 }, { count: 0 }, { count: 2 }, { count: 3 }, { count: 0 }, { count: 0, future: true }])
ok("streak today 0 doesn't break", s.current === 2 && s.best === 3, s)
ok("streak broken", M.computeStreaks([{ count: 1 }, { count: 0 }, { count: 0 }]).current === 0)
ok("streak empty", M.computeStreaks([]).current === 0 && M.computeStreaks(null).best === 0)
const merged = M.mergeSystemDays({ "2026-12-16": { activeMin: 120, codingMin: 60 } }, { "2026-12-16": 999, "2026-12-15": 300 },
                                 { "2026-12-16": 2, "2026-12-14": 1 }, 20, "all", wed)
const d16 = merged.find(c => c.date === "2026-12-16"), d15 = merged.find(c => c.date === "2026-12-15")
ok("merge size+keys", merged.length === 140 && ["date", "activeMin", "codingMin", "commits", "score", "level"].every(k => k in d16))
ok("merge own history beats seed", d16.activeMin === 120 && d16.score === 150, d16)
ok("merge seed fills gaps", d15.activeMin === 300 && d15.codingMin === 0, d15)
ok("merge busiest is level 4", d15.level === 4 && d16.level === 2, [d15.level, d16.level])
const coding = M.mergeSystemDays({ "2026-12-16": { activeMin: 120, codingMin: 60 } }, {}, { "2026-12-14": 1 }, 20, "coding", wed)
ok("merge coding mode", coding.find(c => c.date === "2026-12-16").score === 60 && coding.find(c => c.date === "2026-12-14").score === 15)
ok("merge future scores 0", merged.find(c => c.date === "2026-12-18").score === 0)
ok("formatMinutes", M.formatMinutes(135) === "2h 15m" && M.formatMinutes(42) === "42m" && M.formatMinutes(120) === "2h" && M.formatMinutes(-3) === "0m")

// ── Python: pure parts with fixtures ────────────────────────────────────────────────────────────
const py = code => JSON.parse(execFileSync("python3", ["-I", "-c", "import sys, json; sys.path.insert(0, sys.argv[1]); " + code, root + "tools"], { encoding: "utf8" }))
const gh = py(`import importlib.util as u, datetime as dt
s = u.spec_from_file_location("gha", sys.argv[1] + "/github-activity.py"); m = u.module_from_spec(s); s.loader.exec_module(m)
today = dt.date(2026, 12, 16)
raw = [{"date": (today - dt.timedelta(days=i)).isoformat(), "contributionCount": c, "contributionLevel": l}
       for i, (c, l) in enumerate([(0, "NONE"), (4, "FOURTH_QUARTILE"), (1, "FIRST_QUARTILE"), (0, "NONE"), (2, "SECOND_QUARTILE")])][::-1]
print(json.dumps(m.summarise("me", 7, raw, today)))`)
ok("gh days 140 Sunday-aligned", gh.days.length === 140 && new Date(gh.days[0].date + "T12:00").getDay() === 0, gh.days[0])
ok("gh weeks 20", gh.weeks.length === 20 && gh.weeks[19].total === 5, gh.weeks[19])
ok("gh levels", gh.days.find(d => d.date === "2026-12-15").level === 4 && gh.days.find(d => d.date === "2026-12-12").level === 2)
ok("gh streaks", gh.currentStreak === 2 && gh.longestStreak === 2 && gh.todayCount === 0 && gh.weekCount === 5, gh)
const st = py(`import importlib.util as u
s = u.spec_from_file_location("gwi", sys.argv[1] + "/git-workspace-info.py"); m = u.module_from_spec(s); s.loader.exec_module(m)
print(json.dumps(m.parse_status("# branch.oid abc\\n# branch.head main\\n# branch.ab +2 -1\\n1 M. N... 1 1 1 a b x\\n1 .M N... 1 1 1 a b y\\n1 MM N... 1 1 1 a b z\\n? new.txt\\n")))`)
ok("git status parse", st.branch === "main" && st.ahead === 2 && st.behind === 1 && st.staged === 2 && st.modified === 2 && st.untracked === 1, st)
const boots = py(`import importlib.util as u, datetime as dt
s = u.spec_from_file_location("sas", sys.argv[1] + "/sys-activity-seed.py"); m = u.module_from_spec(s); s.loader.exec_module(m)
t = "IDX BOOT ID FIRST ENTRY LAST ENTRY\\n -1 aa Mon 2026-12-14 22:00:00 CET Tue 2026-12-15 01:30:00 CET\\n  0 bb Wed 2026-12-16 09:00:00 CET Wed 2026-12-16 09:45:00 CET\\n -9 cc Sat 2026-01-03 10:00:00 CET Sat 2026-01-03 11:00:00 CET\\n"
print(json.dumps(m.parse(t, dt.date(2026, 12, 16))))`)
ok("boot seed splits midnight, drops >140d", boots["2026-12-14"] === 120 && boots["2026-12-15"] === 90 && boots["2026-12-16"] === 45 && !("2026-01-03" in boots), boots)

// ── the tools on this machine ────────────────────────────────────────────────────────────────────
const run = (tool, args = []) => JSON.parse(execFileSync(root + "tools/" + tool, args, { encoding: "utf8", timeout: 60000 }))
if (!offline) {
    const live = run("github-activity.py")
    ok("gh live ok", live.ok === true, live.error)
    ok("gh live login", live.login === "bushninjadots", live.login)
    ok("gh live shape", live.days?.length === 140 && live.weeks?.length === 20)
}
const ws = run("git-workspace-info.py")
ok("repos found", ws.ok === true && ws.repos.length > 0 && ws.repos.length <= 10, ws.repos?.length)
ok("chameleon discovered", ws.repos.some(r => r.path.endsWith("/.config/quickshell/chameleon")) || ws.repos.length === 10)
ok("repo shape", ws.repos.every(r => ["name", "path", "branch", "ahead", "behind", "staged", "modified", "untracked", "stashes", "dirty", "lastCommitTs", "commits"].every(k => k in r)))
ok("repos sorted dirty first", ws.repos.findIndex(r => !r.dirty) === -1 || ws.repos.slice(ws.repos.findIndex(r => !r.dirty)).every(r => !r.dirty))
ok("localGitDays map", Object.keys(ws.localGitDays).every(k => /^\d{4}-\d{2}-\d{2}$/.test(k)))
const seed = run("sys-activity-seed.py")
ok("seed ok", seed.ok === true && Object.values(seed.days).every(v => v >= 0 && v <= 1440), seed)

// ── contract on the two services ──────────────────────────────────────────────────────────────────
for (const [f, ceiling] of [["services/GitActivityService.qml", 220], ["services/SystemActivityService.qml", 230]]) {
    const text = readFileSync(root + f, "utf8"), lines = text.split("\n").length
    ok(f + " ≤ " + ceiling + " lines", lines <= ceiling, lines)
    ok(f + " pragma Singleton + qs.services", /^pragma Singleton/m.test(text) && /^import qs\.services$/m.test(text))
    ok(f + " R2 no hex", !/["'`]#[0-9a-fA-F]{3,8}["'`]/.test(text))
    ok(f + " R3 no sh -c", !/["'`](?:ba|z)?sh["'`]\s*,\s*["'`]-c|sh -c/.test(text))
    ok(f + " R5 no JSON clone", !/JSON\.parse\s*\(\s*JSON\.stringify/.test(text))
    ok(f + " R6 no hyprctl", !/hyprctl/.test(text))
    ok(f + " no windowUsers write", !/windowUsers\s*(\+\+|--|[+-]?=)/.test(text))
}
const git = readFileSync(root + "services/GitActivityService.qml", "utf8")
for (const p of ["ghOk", "ghBusy", "ghStale", "ghError", "ghLogin", "ghTotal", "ghToday", "ghWeek", "ghStreak", "ghBestStreak", "ghDays", "ghWeeks",
                 "reposBusy", "repos", "selectedRepoIndex", "activeRepo", "localGitDays"])
    ok("git API " + p, new RegExp("property \\w+ " + p + ":").test(git))
ok("git API methods + IPC", ["function refresh(force)", "function selectRepo(idx)", "function cycleRepo(delta)", 'target: "git"',
                             "function refresh(): void", "function nextRepo(): string", "function status(): string"].every(s => git.includes(s)))
ok("git timers gated on active", (git.match(/running: root\.active/g) || []).length === 2)
const sys = readFileSync(root + "services/SystemActivityService.qml", "utf8")
for (const p of ["days", "codingDays", "todayActiveMin", "todayCodingMin", "todayCommits", "todayHours", "todayProfiles", "topApps", "streak", "codingStreak"])
    ok("sys API " + p, new RegExp("property \\w+ " + p + ":").test(sys))
ok("sys API methods + IPC", ["function formatMinutes(mins)", 'target: "sysactivity"', "function status(): string", "function flush(): string"].every(s => sys.includes(s)))

console.log(fails ? fails + " of " + total + " dev-activity checks FAILED" : "dev-activity-check: " + total + "/" + total + " passed")
process.exit(fails)
