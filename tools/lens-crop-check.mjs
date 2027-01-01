#!/usr/bin/env node
// lens-crop-check — a crop made for Lens never outlives its use, and a picture of yours is never removed.
// Runs the real CaptureService and tools/lens.sh offscreen, with stand-ins for magick, tesseract, curl and friends.
//   node tools/lens-crop-check.mjs
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, utimesSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "lens-crop-"))
const T = join(dir, "tmp"), bin = join(dir, "bin"), app = join(dir, "app"), curlLog = join(dir, "curl.log")
let fails = 0
const ok = (name, good, got = "") => { console.log((good ? "ok   " : "FAIL ") + name + (good ? "" : "  got: " + JSON.stringify(got))); if (!good) fails++ }
try {
    for (const d of [T, bin, app, join(dir, "run")]) mkdirSync(d, { mode: 0o700 })
    const stub = (n, body) => writeFileSync(join(bin, n), "#!/bin/bash\n" + body + "\n", { mode: 0o755 })
    stub("magick", 'echo png > "${@: -1}"')
    stub("zbarimg", "exit 0")
    stub("tesseract", 'if [[ "$1" == --list-langs ]]; then echo eng; exit; fi; sleep 0.3; [[ -e "$TMPDIR/../ocr-fails" ]] && exit 1; echo "some text"')
    stub("curl", `echo "$*" >> "${curlLog}"; sleep 0.4; [[ -e "$TMPDIR/../offline" ]] && exit 6; echo https://lens.google.com/results`)
    for (const n of ["setsid", "songrec", "pw-record", "notify-send", "gpu-screen-recorder"]) stub(n, "exit 0")
    stub("wl-copy", "cat > /dev/null")
    const env = { ...process.env, PATH: bin + ":" + process.env.PATH, TMPDIR: T, HOME: dir, XDG_RUNTIME_DIR: join(dir, "run"), QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "software" }
    delete env.WAYLAND_DISPLAY; delete env.DBUS_SESSION_BUS_ADDRESS
    const lens = (...a) => spawnSync("bash", [join(root, "tools/lens.sh"), ...a], { env, encoding: "utf8" })
    const files = () => readdirSync(T).sort()
    const shot = join(dir, "screenshot.png"); writeFileSync(shot, "mine")

    // ── the script: what it may remove ──
    const crop = () => lens("crop", shot, "0", "0", "4", "4").stdout.trim()
    let f = crop(); ok("a crop is handed to the caller", existsSync(f), f)
    lens("remove", f); ok("remove takes our crop", !existsSync(f))
    const near = ["chameleon-lens-crop.abc.png", "my-chameleon-lens-crop.abcdef.png", "chameleon-lens-crop.abcdef.png.bak", "holiday.png"]
    for (const n of near) { writeFileSync(join(T, n), "x"); lens("remove", join(T, n)) }
    lens("remove", shot); lens("remove", ""); lens("remove", T)
    symlinkSync(shot, join(T, "chameleon-lens-crop.linked.png")); lens("remove", join(T, "chameleon-lens-crop.linked.png"))
    ok("remove leaves everything else", existsSync(shot) && files().length === near.length + 1, files())
    lens("google-own", shot); ok("an upload never removes a picture of yours", existsSync(shot))
    f = crop(); const old = crop(), screen = join(T, "chameleon-lens-screen.AbC123.png"); writeFileSync(screen, "x")
    const hours = Date.now() / 1000 - 7200
    for (const p of [old, screen, ...near.map(n => join(T, n))]) utimesSync(p, hours, hours)
    lens("sweep"); ok("the sweep takes our old leftovers only", existsSync(f) && !existsSync(old) && !existsSync(screen) && files().length === near.length + 2, files())
    for (const n of files()) rmSync(join(T, n))
    rmSync(curlLog, { force: true })

    // ── who may upload: the Google Lens buttons and nothing else ──
    const src = p => readFileSync(join(root, p), "utf8")
    const uses = spawnSync("grep", ["-rnE", "webLens\\(|\"google(-own)?\"|\\b(act|commit)\\(.*\"search\"", "modules", "services", "shell.qml", "--include=*.qml"], { cwd: root, encoding: "utf8" })
        .stdout.trim().split("\n").map(l => l.split(":")[0])
    ok("uploads start only in the capture toast, the Google Lens row and the Lens overlay", [...new Set(uses)].sort().join() ===
        "modules/CaptureToast.qml,modules/Launcher.qml,modules/lens/LensOverlay.qml,services/CaptureService.qml", uses)
    const row = src("modules/Launcher.qml").split("\n").find(l => l.includes('item.kind === "GOOGLE"')) || ""
    ok("the launcher hands the crop over before it closes", row.indexOf("webLens(") > 0 && row.indexOf("webLens(") < row.indexOf("launcherOpen = false"), row)
    ok("both upload buttons say Google", /text: "Google Lens"[^\n]*"search"/.test(src("modules/lens/LensOverlay.qml")) && /GOOGLE LENS: uploads the crop/.test(src("services/CaptureService.qml")))

    if (!hasProgram("quickshell")) { if (!fails) skip("quickshell is not installed (the script cases passed)"); process.exit(1) }
    // ── the service: every way a read can end ──
    for (const s of ["services", "components", "modules", "tools", "presets"]) symlinkSync(join(root, s), join(app, s))
    writeFileSync(join(app, "shell.qml"), `import QtQuick
import Quickshell
import Quickshell.Io
import "services"
ShellRoot {
    id: r
    readonly property string own: "${shot}"
    property int i: -1
    property string file: ""
    property bool fresh: false
    function flag(name, on) { Quickshell.execDetached(on ? ["touch", "${dir}/" + name] : ["rm", "-f", "${dir}/" + name]) }
    // [name, make a crop first?, what to do, ms to wait before looking]
    readonly property var steps: [
        ["settle", false, () => {}, 500],
        ["reading", true, f => CaptureService.lens(f, true), 100],
        ["shown", false, () => {}, 700],
        ["closed", false, () => CaptureService.clearRows(), 250],
        ["closed-early", true, f => { CaptureService.lens(f, true); CaptureService.clearRows() }, 100],
        ["closed-early-done", false, () => {}, 700],
        ["closed-early-end", false, () => CaptureService.clearRows(), 250],
        ["ocr-fails", true, f => { r.flag("ocr-fails", true); CaptureService.lens(f, true) }, 900],
        ["ocr-fails-end", false, () => { r.flag("ocr-fails", false); CaptureService.clearRows() }, 250],
        ["upload-ready", true, f => CaptureService.lens(f, true), 900],
        ["uploading", false, () => { CaptureService.webLens(CaptureService.lensFile); CaptureService.clearRows() }, 200],
        ["uploaded", false, () => {}, 700],
        ["offline-ready", true, f => { r.flag("offline", true); CaptureService.lens(f, true) }, 900],
        ["offline-end", false, () => { CaptureService.webLens(CaptureService.lensFile); CaptureService.clearRows() }, 900],
        ["busy", true, f => { r.flag("offline", false); CaptureService.lens(f, true) }, 100],
        ["busy-second", true, f => CaptureService.lens(f, true), 900],
        ["replaced", true, f => CaptureService.lens(f, true), 900],
        ["song", false, () => CaptureService.songId(), 400],
        ["song-end", false, () => {}, 1200],
        ["yours", false, () => CaptureService.lens(r.own), 900],
        ["yours-end", false, () => { CaptureService.webLens(CaptureService.lensFile); CaptureService.clearRows() }, 900],
        ["viewer", true, f => CaptureService.lens(f, true), 900],
        ["viewer-end", false, () => { CaptureService.openLensFile(); CaptureService.clearRows() }, 300]
    ]
    function next() { i++; if (i >= steps.length) { Qt.quit(); return } fresh = false; if (steps[i][1]) make.running = true; else act("") }
    function act(f) { steps[i][2](f); look.interval = steps[i][3]; look.restart() }
    Process { id: make; command: ["bash", Quickshell.shellDir + "/tools/lens.sh", "crop", r.own, "0", "0", "4", "4"]
        stdout: StdioCollector { onStreamFinished: r.act(text.trim()) } }
    Timer { id: look; onTriggered: ls.running = true }
    Process { id: ls; command: ["ls", "${T}"]
        stdout: StdioCollector { onStreamFinished: { console.log("AT " + r.steps[r.i][0] + "=" + text.trim().split("\\n").filter(x => x.startsWith("chameleon-lens")).length + " last=" + CaptureService.lastShot + " reading=" + CaptureService.reading); Qt.callLater(r.next) } } }
    Component.onCompleted: next()
}
`)
    const run = spawnSync("timeout", ["60", "quickshell", "--no-color", "-n", "-p", app], { env, encoding: "utf8" })
    const out = (run.stdout || "") + (run.stderr || ""), at = {}
    for (const m of out.matchAll(/AT ([\w-]+)=(\d+) last=(\S*) reading=(\w+)/g)) at[m[1]] = { n: Number(m[2]), last: m[3], reading: m[4] }
    const n = (name, step, want) => ok(name, at[step] && at[step].n === want, at[step] ?? out.slice(-1500))
    n("the crop is there while it is read", "reading", 1); n("and while it is shown", "shown", 1); n("closing removes it", "closed", 0)
    n("closing early keeps it until the read ends", "closed-early", 1); n("then it goes", "closed-early-end", 0)
    n("a failed read removes it too", "ocr-fails-end", 0)
    n("closing does not cut off an upload", "uploading", 1); n("the upload removes it at the end", "uploaded", 0)
    n("so does a failed upload", "offline-end", 0)
    n("a crop that comes while another is read is not left over", "busy-second", 1); n("a new crop replaces the old one", "replaced", 1)
    n("Song ID clears it", "song", 0)
    ok("a crop is not kept as the last capture", at.replaced?.last === "", at.replaced)
    ok("your screenshot survives reading, upload and closing", existsSync(shot) && at.yours?.last === shot, at.yours)
    n("a crop opened in a viewer stays for the viewer", "viewer-end", 1)
    const calls = existsSync(curlLog) ? readFileSync(curlLog, "utf8").trim().split("\n") : []
    ok("only the three uploads asked for went out, all to Google", calls.length === 3 && calls.every(c => c.includes("https://lens.google.com/")), calls)
    ok("no errors in the log", !/TypeError|ReferenceError|WARN scene/.test(out), out.match(/.*(TypeError|ReferenceError|WARN scene).*/g))
} finally { rmSync(dir, { recursive: true, force: true }) }
process.exit(fails ? 1 : 0)
