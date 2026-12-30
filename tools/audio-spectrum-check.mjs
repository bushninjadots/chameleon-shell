#!/usr/bin/env node
// audio-spectrum-check — isolated offscreen regression fixture for services/AudioService.qml
// (bd chameleon-9tv.4; docs/reviews/chameleon-widgets-audit.md).
// Covers genuine provider exit (backoff retry + retry-cap EOF + re-demand), intentional stop with
// trailing SIGTERM stdout, multi-consumer refcount + cancelling a pending retry, and the order of cava's bars.
// Never touches live PipeWire, Wayland, or running Quickshell services (uses temp XDG_RUNTIME_DIR,
// QT_QPA_PLATFORM=offscreen, WAYLAND_DISPLAY unset, and a mock cava binary on PATH).
// Run: node tools/audio-spectrum-check.mjs  (exit 0 = pass, 1 = fail, 3 = quickshell missing)
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawn, spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) {
    console.error("[!] quickshell/qs not found")
    process.exit(3)
}

function makeBins(first, rest = 10) {
    const out = [first]
    for (let i = 1; i < 32; i++) out.push(Math.max(0, rest - (i % 5)))
    return out.join(";")
}

const scenarios = [
    {
        name: "crash-and-retry",
        expectedLaunches: 2,
        checkLaunchLog: (lines) => {
            if (lines.length !== 2) return `expected 2 launches, got ${lines.length}`
            for (const line of lines) {
                if (!line.includes("-p ") || !line.includes("/tools/cava-raw.conf")) {
                    return `unexpected cava args: ${line}`
                }
            }
            return null
        },
        mockScript: (logFile, countFile) => `#!/usr/bin/env bash
n=0
[ -f ${JSON.stringify(countFile)} ] && n=$(cat ${JSON.stringify(countFile)})
n=$((n + 1))
echo "$n" > ${JSON.stringify(countFile)}
printf '%s|%s\\n' "$n" "$*" >> ${JSON.stringify(logFile)}
if [ "$n" -eq 1 ]; then
    echo "${makeBins(80, 70)}"
    sleep 0.12
    exit 1
fi
echo "${makeBins(40, 30)}"
sleep 10 &
wait
`,
        driverQml: () => `import QtQuick
import Quickshell
import "services"

ShellRoot {
    id: root
    property bool sawFrame1: false
    property bool sawFrame2: false
    property int phase: 0

    function allZero(arr) {
        if (!arr || arr.length !== 32) return false
        for (let i = 0; i < arr.length; i++) if (arr[i] !== 0) return false
        return true
    }
    function maxBin(arr) {
        let m = 0
        for (let i = 0; i < arr.length; i++) if (arr[i] > m) m = arr[i]
        return m
    }
    function fail(msg) { console.log("CHECK_FAIL " + msg); Qt.quit() }

    Connections {
        target: AudioService
        function onSpectrumChanged() {
            const m = root.maxBin(AudioService.spectrum)
            if (root.phase === 1 && !root.sawFrame1 && m > 0.7) {
                root.sawFrame1 = true
                if (AudioService.spectrum.length !== 32) { root.fail("frame1 len=" + AudioService.spectrum.length); return }
                if (Math.abs(m - 0.8) > 0.001) { root.fail("frame1 max=" + m); return }
                if (AudioService.cavaRetries !== 0) { root.fail("frame1 retries=" + AudioService.cavaRetries); return }
                postExitTimer.start()
                postRetryTimer.start()
            } else if (root.phase === 2 && !root.sawFrame2 && m > 0.3) {
                root.sawFrame2 = true
                if (Math.abs(m - 0.4) > 0.001) { root.fail("frame2 max=" + m); return }
                if (AudioService.cavaRetries !== 0) { root.fail("frame2 retries=" + AudioService.cavaRetries); return }
            }
        }
    }

    Timer {
        id: postExitTimer
        interval: 450
        onTriggered: {
            if (!AudioService.spectrumActive) { root.fail("after exit spectrumActive=false"); return }
            if (!root.allZero(AudioService.spectrum)) {
                root.fail("after exit stale spectrum max=" + root.maxBin(AudioService.spectrum))
                return
            }
            root.phase = 2
        }
    }

    Timer {
        id: postRetryTimer
        interval: 3800
        onTriggered: {
            if (!root.sawFrame2) { root.fail("after retry never saw frame2 max=" + root.maxBin(AudioService.spectrum)); return }
            if (AudioService.cavaRetries !== 0) { root.fail("after retry retries=" + AudioService.cavaRetries); return }
            AudioService.spectrumUsers = 0
            afterStopTimer.start()
        }
    }

    Timer {
        id: afterStopTimer
        interval: 200
        onTriggered: {
            if (AudioService.spectrumActive) { root.fail("cleanup spectrumActive=true"); return }
            if (!root.allZero(AudioService.spectrum)) { root.fail("cleanup nonzero max=" + root.maxBin(AudioService.spectrum)); return }
            console.log("CHECK_PASS crash-and-retry")
            Qt.quit()
        }
    }

    Component.onCompleted: {
        if (AudioService.sink !== null) { root.fail("expected isolated null sink"); return }
        if (AudioService.spectrumActive) { root.fail("init spectrumActive=true"); return }
        if (!root.allZero(AudioService.spectrum)) { root.fail("init spectrum nonzero"); return }
        root.phase = 1
        AudioService.spectrumUsers = 1
    }
}
`
    },
    {
        name: "retry-cap-eof",
        expectedLaunches: 2,
        checkLaunchLog: (lines) => lines.length === 2 ? null : `expected 2 launches, got ${lines.length}`,
        mockScript: (logFile, countFile) => `#!/usr/bin/env bash
n=0
[ -f ${JSON.stringify(countFile)} ] && n=$(cat ${JSON.stringify(countFile)})
n=$((n + 1))
echo "$n" > ${JSON.stringify(countFile)}
printf '%s|%s\\n' "$n" "$*" >> ${JSON.stringify(logFile)}
if [ "$n" -eq 1 ]; then
    echo "${makeBins(75, 65)}"
    sleep 0.25
    exit 0
fi
echo "${makeBins(55, 45)}"
sleep 10 &
wait
`,
        driverQml: () => `import QtQuick
import Quickshell
import "services"

ShellRoot {
    id: root
    property bool sawFrame1: false
    property bool sawFrame2: false
    property int phase: 0

    function allZero(arr) {
        if (!arr || arr.length !== 32) return false
        for (let i = 0; i < arr.length; i++) if (arr[i] !== 0) return false
        return true
    }
    function maxBin(arr) {
        let m = 0
        for (let i = 0; i < arr.length; i++) if (arr[i] > m) m = arr[i]
        return m
    }
    function fail(msg) { console.log("CHECK_FAIL " + msg); Qt.quit() }

    Connections {
        target: AudioService
        function onSpectrumChanged() {
            const m = root.maxBin(AudioService.spectrum)
            if (root.phase === 1 && !root.sawFrame1 && m > 0.7) {
                root.sawFrame1 = true
                AudioService.cavaRetries = 5
                postEofTimer.start()
            } else if (root.phase === 1 && root.sawFrame1 && m > 0.5) {
                root.fail("unexpected retry at cap during phase 1 max=" + m)
            } else if (root.phase === 2 && !root.sawFrame2 && m > 0.5) {
                root.sawFrame2 = true
                if (Math.abs(m - 0.55) > 0.001) { root.fail("redemand max=" + m); return }
                if (AudioService.cavaRetries !== 0) { root.fail("redemand retries=" + AudioService.cavaRetries); return }
            }
        }
    }

    Timer {
        id: postEofTimer
        interval: 450
        onTriggered: {
            if (!AudioService.spectrumActive) { root.fail("postEof spectrumActive=false"); return }
            if (AudioService.cavaRetries !== 5) { root.fail("postEof retries=" + AudioService.cavaRetries); return }
            if (!root.allZero(AudioService.spectrum)) {
                root.fail("postEof stale spectrum at retry cap max=" + root.maxBin(AudioService.spectrum))
                return
            }
            stayQuietTimer.start()
        }
    }

    Timer {
        id: stayQuietTimer
        interval: 600
        onTriggered: {
            if (AudioService.cavaRetries !== 5) { root.fail("stayQuiet retries=" + AudioService.cavaRetries); return }
            if (!root.allZero(AudioService.spectrum)) { root.fail("stayQuiet nonzero"); return }
            AudioService.spectrumUsers = 0
            redemandTimer.start()
        }
    }

    Timer {
        id: redemandTimer
        interval: 80
        onTriggered: {
            root.phase = 2
            AudioService.spectrumUsers = 1
            verifyRedemandTimer.start()
        }
    }

    Timer {
        id: verifyRedemandTimer
        property int waited: 0
        interval: 500
        onTriggered: {
            // a busy machine can take longer than one round to start the stand-in
            if (!root.sawFrame2 && ++waited < 10) { restart(); return }
            if (!root.sawFrame2) { root.fail("redemand never received frame2"); return }
            AudioService.spectrumUsers = 0
            console.log("CHECK_PASS retry-cap-eof")
            Qt.quit()
        }
    }

    Component.onCompleted: {
        root.phase = 1
        AudioService.spectrumUsers = 1
    }
}
`
    },
    {
        name: "intentional-stop-trailing",
        expectedLaunches: 1,
        checkLaunchLog: (lines) => lines.length === 1 ? null : `expected 1 launch, got ${lines.length}`,
        mockScript: (logFile, countFile) => `#!/usr/bin/env bash
n=0
[ -f ${JSON.stringify(countFile)} ] && n=$(cat ${JSON.stringify(countFile)})
n=$((n + 1))
echo "$n" > ${JSON.stringify(countFile)}
printf '%s|%s\\n' "$n" "$*" >> ${JSON.stringify(logFile)}
trap 'echo "${makeBins(99, 99)}"; exit 0' TERM
echo "${makeBins(85, 75)}"
sleep 10 &
wait
`,
        driverQml: () => `import QtQuick
import Quickshell
import "services"

ShellRoot {
    id: root
    property bool stopped: false

    function allZero(arr) {
        if (!arr || arr.length !== 32) return false
        for (let i = 0; i < arr.length; i++) if (arr[i] !== 0) return false
        return true
    }
    function maxBin(arr) {
        let m = 0
        for (let i = 0; i < arr.length; i++) if (arr[i] > m) m = arr[i]
        return m
    }
    function fail(msg) { console.log("CHECK_FAIL " + msg); Qt.quit() }

    Connections {
        target: AudioService
        function onSpectrumChanged() {
            const m = root.maxBin(AudioService.spectrum)
            if (!root.stopped && m > 0.8) {
                stopTimer.start()
            } else if (root.stopped && m > 0) {
                root.fail("trailing frame accepted after intentional stop max=" + m)
            }
        }
    }

    Timer {
        id: stopTimer
        interval: 20
        onTriggered: {
            root.stopped = true
            AudioService.spectrumUsers = 0
            if (AudioService.spectrumActive) { root.fail("stop spectrumActive=true"); return }
            if (!root.allZero(AudioService.spectrum)) { root.fail("immediate stop nonzero"); return }
            afterTermTimer.start()
            pastBackoffTimer.start()
        }
    }

    Timer {
        id: afterTermTimer
        interval: 450
        onTriggered: {
            if (AudioService.spectrumActive) { root.fail("afterTerm spectrumActive=true"); return }
            if (!root.allZero(AudioService.spectrum)) {
                root.fail("afterTerm trailing stdout leaked max=" + root.maxBin(AudioService.spectrum))
                return
            }
        }
    }

    Timer {
        id: pastBackoffTimer
        interval: 3400
        onTriggered: {
            if (AudioService.spectrumActive) { root.fail("pastBackoff spectrumActive=true"); return }
            if (AudioService.cavaRetries !== 0) { root.fail("pastBackoff retries=" + AudioService.cavaRetries); return }
            if (!root.allZero(AudioService.spectrum)) { root.fail("pastBackoff nonzero"); return }
            console.log("CHECK_PASS intentional-stop-trailing")
            Qt.quit()
        }
    }

    Component.onCompleted: AudioService.spectrumUsers = 1
}
`
    },
    {
        name: "refcount-and-cancel-retry",
        expectedLaunches: 1,
        checkLaunchLog: (lines) => lines.length === 1 ? null : `expected 1 launch (pending retry cancelled), got ${lines.length}`,
        mockScript: (logFile, countFile) => `#!/usr/bin/env bash
n=0
[ -f ${JSON.stringify(countFile)} ] && n=$(cat ${JSON.stringify(countFile)})
n=$((n + 1))
echo "$n" > ${JSON.stringify(countFile)}
printf '%s|%s\\n' "$n" "$*" >> ${JSON.stringify(logFile)}
if [ "$n" -eq 1 ]; then
    echo "${makeBins(60, 50)}"
    sleep 0.45
    exit 1
fi
echo "${makeBins(90, 90)}"
sleep 10 &
wait
`,
        driverQml: () => `import QtQuick
import Quickshell
import "services"

ShellRoot {
    id: root
    property bool sawFrame1: false

    function allZero(arr) {
        if (!arr || arr.length !== 32) return false
        for (let i = 0; i < arr.length; i++) if (arr[i] !== 0) return false
        return true
    }
    function maxBin(arr) {
        let m = 0
        for (let i = 0; i < arr.length; i++) if (arr[i] > m) m = arr[i]
        return m
    }
    function fail(msg) { console.log("CHECK_FAIL " + msg); Qt.quit() }

    Connections {
        target: AudioService
        function onSpectrumChanged() {
            const m = root.maxBin(AudioService.spectrum)
            if (!root.sawFrame1 && m > 0.55) {
                root.sawFrame1 = true
                AudioService.spectrumUsers = 2
                if (!AudioService.spectrumActive) { root.fail("users=2 inactive"); return }
                dropOneTimer.start()
                stillAliveTimer.start()
                afterExitTimer.start()
            } else if (root.sawFrame1 && m > 0.7) {
                root.fail("unexpected retry launch max=" + m)
            }
        }
    }

    Timer {
        id: dropOneTimer
        interval: 80
        onTriggered: {
            AudioService.spectrumUsers = 1
            if (!AudioService.spectrumActive) { root.fail("users 2->1 inactive"); return }
            if (Math.abs(root.maxBin(AudioService.spectrum) - 0.6) > 0.001) {
                root.fail("users 2->1 cleared early max=" + root.maxBin(AudioService.spectrum))
                return
            }
        }
    }

    Timer {
        id: stillAliveTimer
        interval: 220
        onTriggered: {
            if (!AudioService.spectrumActive) { root.fail("stillAlive inactive"); return }
            if (Math.abs(root.maxBin(AudioService.spectrum) - 0.6) > 0.001) {
                root.fail("stillAlive unexpected max=" + root.maxBin(AudioService.spectrum))
                return
            }
        }
    }

    Timer {
        id: afterExitTimer
        interval: 700
        onTriggered: {
            if (!AudioService.spectrumActive) { root.fail("afterExit with 1 user inactive"); return }
            if (!root.allZero(AudioService.spectrum)) {
                root.fail("afterExit stale spectrum with 1 user max=" + root.maxBin(AudioService.spectrum))
                return
            }
            // Cancel pending backoff retry by dropping final user to 0
            AudioService.spectrumUsers = 0
            pastBackoffTimer.start()
        }
    }

    Timer {
        id: pastBackoffTimer
        interval: 3500
        onTriggered: {
            if (AudioService.spectrumActive) { root.fail("pastBackoff active"); return }
            if (AudioService.cavaRetries !== 0) { root.fail("pastBackoff retries=" + AudioService.cavaRetries); return }
            if (!root.allZero(AudioService.spectrum)) { root.fail("pastBackoff nonzero"); return }
            console.log("CHECK_PASS refcount-and-cancel-retry")
            Qt.quit()
        }
    }

    Component.onCompleted: AudioService.spectrumUsers = 1
}
`
    }
]

function runScenario(sc) {
    return new Promise((resolve) => {
        const dir = mkdtempSync(join(tmpdir(), "cham-audio-spec-"))
        const shellDir = join(dir, "shell")
        const binDir = join(dir, "bin")
        const runDir = join(dir, "run")
        const logFile = join(dir, "launches.log")
        const countFile = join(dir, "count")

        mkdirSync(join(shellDir, "services"), { recursive: true })
        mkdirSync(join(shellDir, "tools"), { recursive: true })
        mkdirSync(binDir, { recursive: true })
        mkdirSync(runDir, { recursive: true })

        symlinkSync(join(root, "services/AudioService.qml"), join(shellDir, "services/AudioService.qml"))
        symlinkSync(join(root, "tools/pdeath-exec.sh"), join(shellDir, "tools/pdeath-exec.sh"))
        symlinkSync(join(root, "tools/cava-raw.conf"), join(shellDir, "tools/cava-raw.conf"))

        const mockPath = join(binDir, "cava")
        writeFileSync(mockPath, sc.mockScript(logFile, countFile))
        chmodSync(mockPath, 0o755)
        writeFileSync(join(shellDir, "shell.qml"), sc.driverQml())

        const env = { ...process.env }
        delete env.WAYLAND_DISPLAY
        env.QT_QPA_PLATFORM = "offscreen"
        env.XDG_RUNTIME_DIR = runDir
        env.PATH = `${binDir}:${process.env.PATH || ""}`

        const proc = spawn(qsBin, ["--no-color", "-p", shellDir], { env })
        let out = ""
        proc.stdout.on("data", d => { out += d.toString() })
        proc.stderr.on("data", d => { out += d.toString() })

        let timedOut = false
        const timer = setTimeout(() => {
            timedOut = true
            proc.kill("SIGKILL")
        }, 12000)

        proc.on("close", (code, signal) => {
            clearTimeout(timer)
            try {
                const lines = out.split(/\r?\n/)
                const unexpected = lines.filter(l =>
                    (/\b(ERROR|WARN|FATAL)\b/.test(l) || /TypeError|ReferenceError|SyntaxError/.test(l))
                    && !l.includes("quickshell.service.pipewire.loop: Failed to connect pipewire context")
                )
                const fails = lines.filter(l => l.includes("CHECK_FAIL"))
                const passed = lines.some(l => l.includes(`CHECK_PASS ${sc.name}`))
                const launchLines = existsSync(logFile)
                    ? readFileSync(logFile, "utf8").trim().split(/\r?\n/).filter(Boolean)
                    : []
                const logErr = sc.checkLaunchLog ? sc.checkLaunchLog(launchLines) : null
                resolve({
                    name: sc.name,
                    ok: !timedOut && code === 0 && passed && fails.length === 0 && unexpected.length === 0 && !logErr,
                    timedOut,
                    code,
                    signal,
                    fails,
                    unexpected,
                    logErr,
                    passed,
                    out
                })
            } finally {
                rmSync(dir, { recursive: true, force: true })
            }
        })
    })
}

const results = await Promise.all(scenarios.map(runScenario))
let failed = 0
for (const r of results) {
    if (r.ok) {
        console.log(`PASS ${r.name}`)
    } else {
        failed++
        const detail = r.fails.length ? r.fails.join("; ")
            : r.logErr ? r.logErr
            : r.unexpected.length ? `unexpected log: ${r.unexpected.join("; ")}`
            : r.timedOut ? "timeout"
            : `exit=${r.code} sig=${r.signal} passed=${r.passed}`
        console.log(`FAIL ${r.name}: ${detail}`)
    }
}

// The stream runs from low to high. With cava's default of two channels it holds both back to back, bass in the middle,
// and every visualiser that takes its first bars as the bass (FrameMusicMath, InkMath, SilkAudio …) misses the drums.
const conf = readFileSync(join(root, "tools/cava-raw.conf"), "utf8").split("\n").map(l => l.replace(/\s/g, ""))
const bins = /spectrumBins: (\d+)/.exec(readFileSync(join(root, "services/AudioService.qml"), "utf8"))[1]
const outputPart = conf.slice(conf.indexOf("[output]"))
const lowToHigh = outputPart.includes("channels=mono") && outputPart.includes("mono_option=average") && conf.includes(`bars=${bins}`)
if (!lowToHigh) failed++
console.log(`${lowToHigh ? "PASS" : "FAIL"} one channel, ${bins} bars from low to high`)
process.exit(failed > 0 ? 1 : 0)
