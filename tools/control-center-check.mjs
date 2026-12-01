#!/usr/bin/env node
// control-center-check — unit tests for modules/bento/ControlCenterLayout.js + isolated offscreen
// Quickshell checks for services/ControlCenterService.qml (notes, layout persistence, mock picker).
// Run: node tools/control-center-check.mjs
import assert from "node:assert/strict"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawn, spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const layoutJsPath = join(root, "modules/bento/ControlCenterLayout.js")
assert.ok(existsSync(layoutJsPath), "missing modules/bento/ControlCenterLayout.js")

const layoutSrc = readFileSync(layoutJsPath, "utf8")
const L = {}
vm.runInNewContext(
    layoutSrc.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(L, { ALL_CARDS, DEFAULT_BAYS, CARD_META, normalizeLayout, moveCard, moveCardByDelta, hideCard, showCard, findCardBay, clampSlabWidth, monthGrid, sortNotes })",
    { L, Array, Date, Math, Number, Object, String }
)

let passed = 0
function check(name, fn) {
    fn()
    passed++
    console.log("PASS " + name)
}

check("normalizeLayout-defaults-and-corrupt-input", () => {
    const def = L.normalizeLayout(null, null)
    assert.deepEqual(JSON.parse(JSON.stringify(def)), {
        bays: [["profile", "calendar"], ["media", "notes"], ["controls", "telemetry"]],
        hidden: []
    })
    const dup = L.normalizeLayout(
        [["profile", "profile", "bogus"], ["media"], [], ["notes"]],
        ["calendar", "calendar", "bogus", "profile"]
    )
    assert.deepEqual(JSON.parse(JSON.stringify(dup)), {
        bays: [["profile"], ["media", "notes"], ["controls", "telemetry"]],
        hidden: ["calendar"]
    })
})

check("moveCard-across-bays-and-empty-bay", () => {
    let state = L.normalizeLayout(L.DEFAULT_BAYS, [])
    // Move controls & telemetry out of bay 2 so bay 2 becomes empty
    state = L.moveCard(state.bays, state.hidden, "controls", 0, 0)
    state = L.moveCard(state.bays, state.hidden, "telemetry", 1, 2)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[2])), [])
    assert.equal(L.findCardBay(state.bays, "controls"), 0)
    // Move back into empty bay 2
    state = L.moveCard(state.bays, state.hidden, "controls", 2, 0)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[2])), ["controls"])
    assert.equal(L.findCardBay(state.bays, "controls"), 2)
})

check("moveCardByDelta-and-hide-show-fallback", () => {
    let state = L.normalizeLayout(L.DEFAULT_BAYS, [])
    state = L.moveCardByDelta(state.bays, state.hidden, "profile", 0, 1)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[0])), ["calendar", "profile"])
    state = L.moveCardByDelta(state.bays, state.hidden, "profile", 1, 0)
    assert.deepEqual(JSON.parse(JSON.stringify(state.bays[1])), ["media", "profile", "notes"])
    // Hide controls -> findCardBay falls back to 2
    state = L.hideCard(state.bays, state.hidden, "controls")
    assert.deepEqual(JSON.parse(JSON.stringify(state.hidden)), ["controls"])
    assert.equal(L.findCardBay(state.bays, "controls"), 2)
    state = L.showCard(state.bays, state.hidden, "controls", 2)
    assert.deepEqual(JSON.parse(JSON.stringify(state.hidden)), [])
    assert.equal(L.findCardBay(state.bays, "controls"), 2)
})

check("clampSlabWidth-breakpoints", () => {
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(1920))), { twoCol: false, panelW: 820 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(920))), { twoCol: false, panelW: 820 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(900))), { twoCol: true, panelW: 600 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(500))), { twoCol: true, panelW: 476 })
    assert.deepEqual(JSON.parse(JSON.stringify(L.clampSlabWidth(400))), { twoCol: true, panelW: 430 })
})

check("monthGrid-dec-2026-and-leap-feb-2024", () => {
    const dec = L.monthGrid(2026, 11, new Date(2026, 11, 1))
    assert.equal(dec.length, 42)
    // Dec 1, 2026 is Tuesday -> index 1 (Monday-first: index 0 is Nov 30)
    assert.equal(dec[0].day, 30)
    assert.equal(dec[0].inMonth, false)
    assert.equal(dec[1].day, 1)
    assert.equal(dec[1].inMonth, true)
    assert.equal(dec[1].isToday, true)
    assert.equal(dec[31].day, 31)
    assert.equal(dec[31].inMonth, true)

    // Feb 2024 leap year: Feb 1 is Thursday (index 3), has 29 days -> Feb 29 at index 31
    const feb = L.monthGrid(2024, 1, new Date(2026, 11, 1))
    assert.equal(feb[3].day, 1)
    assert.equal(feb[3].inMonth, true)
    assert.equal(feb[31].day, 29)
    assert.equal(feb[31].inMonth, true)
    assert.equal(feb[32].day, 1)
    assert.equal(feb[32].inMonth, false)
})

check("sortNotes-pinned-first-then-updated", () => {
    const sorted = L.sortNotes([
        { id: "1", text: "a", pinned: false, done: false, updatedAt: 10 },
        { id: "2", text: "b", pinned: true, done: false, updatedAt: 5 },
        { id: "3", text: "c", pinned: false, done: false, updatedAt: 20 },
        { id: "4", text: "d", pinned: true, done: false, updatedAt: 15 }
    ])
    assert.deepEqual(sorted.map(n => n.id), ["4", "2", "3", "1"])
})

const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) {
    console.error("[!] quickshell/qs not found")
    process.exit(3)
}

function runServiceTest() {
    return new Promise((resolve, reject) => {
        const dir = mkdtempSync(join(tmpdir(), "cham-cc-svc-"))
        const homeDir = join(dir, "home")
        const binDir = join(dir, "bin")
        const runDir = join(dir, "run")
        const shellDir = join(dir, "shell")
        const imgFile = join(dir, "picked-banner.png")
        writeFileSync(imgFile, "fake-png")

        mkdirSync(join(homeDir, ".config"), { recursive: true })
        mkdirSync(join(homeDir, ".cache"), { recursive: true })
        mkdirSync(binDir, { recursive: true })
        mkdirSync(runDir, { recursive: true })
        mkdirSync(join(shellDir, "services"), { recursive: true })
        mkdirSync(join(shellDir, "modules/bento"), { recursive: true })
        mkdirSync(join(shellDir, "tools"), { recursive: true })

        symlinkSync(join(root, "services/ControlCenterService.qml"), join(shellDir, "services/ControlCenterService.qml"))
        symlinkSync(join(root, "modules/bento/ControlCenterLayout.js"), join(shellDir, "modules/bento/ControlCenterLayout.js"))
        symlinkSync(join(root, "tools/pick-image.sh"), join(shellDir, "tools/pick-image.sh"))

        const zenityMock = join(binDir, "zenity")
        writeFileSync(zenityMock, `#!/usr/bin/env bash\necho ${JSON.stringify(imgFile)}\n`)
        chmodSync(zenityMock, 0o755)

        writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import "services"

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    Component.onCompleted: {
        ControlCenterService.moveCard("notes", 0, 0)
        ControlCenterService.addNote("First note")
        ControlCenterService.addNote("Pinned note")
        const lastId = ControlCenterService.notes[0].id
        ControlCenterService.toggleNotePin(lastId)
        ControlCenterService.pickImage("banner")
        waitPick.start()
    }
    Timer {
        id: waitPick
        interval: 450
        onTriggered: {
            if (ControlCenterService.pickingImage) { root.fail("still picking"); return }
            if (ControlCenterService.bannerPath !== ${JSON.stringify(imgFile)}) {
                root.fail("bannerPath=" + ControlCenterService.bannerPath); return
            }
            if (ControlCenterService.syncBannerWithWallpaper) {
                root.fail("syncBannerWithWallpaper did not turn off"); return
            }
            if (ControlCenterService.bays[0][0] !== "notes") {
                root.fail("bays[0][0]=" + ControlCenterService.bays[0][0]); return
            }
            if (ControlCenterService.notes.length !== 2 || !ControlCenterService.notes[0].pinned) {
                root.fail("notes state wrong"); return
            }
            console.log("CHECK_PASS service-roundtrip")
            Qt.quit()
        }
    }
}
`)

        const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen", PATH: `${binDir}:${process.env.PATH || ""}` }
        delete env.WAYLAND_DISPLAY

        const proc = spawn(qsBin, ["--no-color", "-p", shellDir], { env })
        let out = ""
        proc.stdout.on("data", d => { out += d.toString() })
        proc.stderr.on("data", d => { out += d.toString() })
        const timer = setTimeout(() => { proc.kill("SIGKILL") }, 8000)

        proc.on("close", (code) => {
            clearTimeout(timer)
            try {
                const lines = out.split(/\r?\n/)
                const unexpected = lines.filter(l => /\b(ERROR|WARN|FATAL)\b/.test(l) || /TypeError|ReferenceError|SyntaxError/.test(l))
                const fails = lines.filter(l => l.includes("CHECK_FAIL"))
                const ok = code === 0 && lines.some(l => l.includes("CHECK_PASS service-roundtrip")) && fails.length === 0 && unexpected.length === 0
                if (!ok) {
                    reject(new Error(`service test failed: fails=${fails.join(";")} unexpected=${unexpected.join(";")} out=${out}`))
                    return
                }
                const ccJson = JSON.parse(readFileSync(join(homeDir, ".local/state/chameleon/control-center.json"), "utf8"))
                const notesJson = JSON.parse(readFileSync(join(homeDir, ".local/state/chameleon/notes.json"), "utf8"))
                assert.equal(ccJson.bays[0][0], "notes")
                assert.equal(ccJson.bannerPath, imgFile)
                assert.equal(ccJson.syncBannerWithWallpaper, false)
                assert.equal(notesJson.notes.length, 2)
                assert.equal(notesJson.notes[0].text, "Pinned note")
                resolve()
            } catch (e) {
                reject(e)
            } finally {
                rmSync(dir, { recursive: true, force: true })
            }
        })
    })
}

await runServiceTest()
passed++
console.log("PASS service-roundtrip")
console.log(`ALL ${passed} CHECKS PASSED`)
