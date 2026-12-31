#!/usr/bin/env node
// dynamic-pill-check — validates ActivityLogic, Geometry cutout paths (wide/medium/narrow + bottom inversion),
// BarGeometry cutout/pill-only metrics, StateValidator bounds, static QML hygiene, and offscreen DynamicPillHost runtime.
import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")

const context = {}
vm.runInNewContext(stripQs(readFileSync(join(root, "services/ContextLogic.js"), "utf8")), context)
ok("game wins on battery", context.detect({class: "steam_app_1086940"}, true, true, false) === "gaming")
ok("fullscreen browser is not a game", context.detect({class: "zen", fullscreen: 2}, false, false, false) === "normal")
ok("DND precedes battery", context.detect(null, true, true, true) === "focus")
ok("battery precedes media", context.detect(null, true, true, false) === "battery")
ok("coding precedes media", context.detect({class: "herdr-app"}, false, true, false) === "coding")
ok("media", context.detect(null, false, true, false) === "music")
ok("screenSharing -> presentation", context.detect({class: "steam_app_1086940"}, true, true, true, { screenSharing: true }) === "presentation")
ok("focusTimer -> focus", context.detect(null, true, true, false, { focusTimer: true }) === "focus")
ok("neovide -> coding", context.detect({class: "neovide"}, false, false, false) === "coding")
ok("lutris -> gaming", context.detect({class: "lutris"}, false, false, false) === "gaming")

const CR = {}
vm.runInNewContext(stripQs(readFileSync(join(root, "services/ContextRules.js"), "utf8")) + "\n;Object.assign(CR, { effects })", { CR, String })
ok("ContextRules gaming suspends FX and scales poll", CR.effects("gaming").lowMotion && CR.effects("gaming").suspendHyprFx && CR.effects("gaming").pollScale === 2.0)
ok("ContextRules presentation hides all toasts", CR.effects("presentation").hideAllToasts && CR.effects("presentation").suspendOverlays)
ok("ContextRules coding elevates herdr", CR.effects("coding").elevateHerdr && !CR.effects("coding").lowMotion)
ok("ContextRules music expands media", CR.effects("music").expandMedia)
ok("ContextRules normal keeps defaults", !CR.effects("normal").lowMotion && !CR.effects("normal").quietToasts)

// 1. ActivityLogic pure JS tests
const AL = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/ActivityLogic.js"), "utf8"))
    + "\n;Object.assign(AL, { ALL_EVENTS, clamp, eventKeyForKind, toRoman, fmtTime, resolveState, phaseOf, modeOfKind, comesBack, spanText, pillSize, islandPath })",
    { AL, Math, String, Number, Array, Object, Boolean }
)

ok("eventKeyForKind maps notify -> notifications", AL.eventKeyForKind("notify") === "notifications")
ok("eventKeyForKind preserves music", AL.eventKeyForKind("music") === "music")
ok("toRoman maps 1..5", [1, 2, 3, 4, 5].map(AL.toRoman).join(",") === "I,II,III,IV,V")
ok("fmtTime formats 125s -> 2:05", AL.fmtTime(125) === "2:05")
ok("resolveState: expanded overrides all", AL.resolveState({ expanded: true, transientKind: "notify" }) === "expanded")
ok("resolveState: critical notify stays active when unfocused",
    AL.resolveState({ transientKind: "notify", transientUrgency: "critical", isFocused: false, hovered: false }) === "notify")
ok("resolveState: respects disabled event",
    AL.resolveState({ events: ["music"], transientKind: "volume", isFocused: true }) === "idle")
ok("resolveState: hovered playing media resolves media",
    AL.resolveState({ hovered: true, hasPlayer: true, playing: true }) === "media")
ok("resolveState: herdr/recording/timer/transfer",
    AL.resolveState({ transientKind: "herdr", isFocused: true }) === "herdr"
    && AL.resolveState({ recording: true, isFocused: true }) === "recording"
    && AL.resolveState({ activeTimerText: "04:12", isFocused: true }) === "timer"
    && AL.resolveState({ activeTransfer: true, isFocused: true }) === "transfer")
ok("resolveState: unfocused monitor suppresses routine events",
    AL.resolveState({ recording: true, isFocused: false, hovered: false }) === "idle"
    && AL.resolveState({ transientKind: "volume", isFocused: false, hovered: false }) === "idle")
ok("pillSize expanded is 410x152", AL.pillSize("expanded", 36).w === 410 && AL.pillSize("expanded", 36).h === 152)
ok("pillSize new modes", AL.pillSize("herdr", 36).w === 360 && AL.pillSize("recording", 36).w === 236 && AL.pillSize("timer", 36).w === 248 && AL.pillSize("transfer", 36).w === 300)

// how much of the pop-up is shown, and what may cover what
ok("phaseOf: news is whole, nothing is nothing", AL.phaseOf("volume", true, false, true) === "full" && AL.phaseOf("idle", false, false, false) === "none" && AL.phaseOf("", false, true, false) === "none")
ok("phaseOf: a timer is announced, then left to the clock", AL.phaseOf("timer", false, true, true) === "full" && AL.phaseOf("timer", false, false, true) === "none")
ok("phaseOf: without a clock it stays as one line", AL.phaseOf("timer", false, false, false) === "slim" && AL.phaseOf("recording", false, false, false) === "slim")
ok("phaseOf: a transfer keeps its line even with a clock", AL.phaseOf("transfer", false, false, true) === "slim")
ok("comesBack: an unread alert survives the volume, not a newer alert",
    AL.comesBack("notify", "volume") && AL.comesBack("herdr", "charging") && !AL.comesBack("notify", "notify") && !AL.comesBack("volume", "charging"))
ok("resolveState: the visualiser stays on the focused screen, behind news",
    AL.resolveState({ visualiser: true, events: [] }) === "media" && AL.resolveState({ visualiser: true, isFocused: false }) === "idle"
    && AL.resolveState({ visualiser: true, transientKind: "volume" }) === "volume" && AL.resolveState({ visualiser: true, recording: true }) === "recording")
ok("modeOfKind", AL.modeOfKind("music") === "media" && AL.modeOfKind("notify") === "notify" && AL.modeOfKind(undefined) === "")
ok("spanText", AL.spanText(4800, "h", "min") === "1 h 20 min" && AL.spanText(2100, "h", "min") === "35 min" && AL.spanText(7200, "h", "min") === "2 h" && AL.spanText(0, "h", "min") === "" && AL.spanText(undefined, "h", "min") === "")

// 2. Geometry cutout path safety (wide/medium/narrow, top + bottom)
const G = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "components/Geometry.js"), "utf8"))
    + "\n;Object.assign(G, { path, cutoutBase, cutoutPath })",
    { G, Math, String, Number, Array, Object, isFinite }
)

for (const w of [1440, 600, 160]) {
    for (const edge of ["top", "bottom"]) {
        const d = G.path(w, 36, {
            edge,
            cutout: { cx: w * 0.5, w: 168, h: 30, gap: 10, depthFrac: 0.92, slant: 0.9 },
            corners: edge === "bottom"
                ? { tl: { chamfer: 14, radius: 0 }, tr: { chamfer: 0, radius: 0 }, br: { chamfer: 14, radius: 0 }, bl: { chamfer: 0, radius: 0 } }
                : { tl: { chamfer: 0, radius: 0 }, tr: { chamfer: 14, radius: 0 }, br: { chamfer: 0, radius: 0 }, bl: { chamfer: 14, radius: 0 } }
        })
        ok(`Geometry cutout w=${w} edge=${edge} has no NaN/undefined`,
            d.startsWith("M ") && d.endsWith(" Z") && !/NaN|undefined/.test(d), d.slice(0, 120))
    }
}

const dRoundCut = G.path(1440, 34, {
    edge: "top", radius: 14, chamfer: 0,
    cutout: { cx: 720, w: 168, h: 26, gap: 10, depthFrac: 0.92, slant: 0.35, radius: 8 }
})
ok("Geometry rounded cutout emits quadratic fillets cleanly",
    dRoundCut.startsWith("M ") && dRoundCut.endsWith(" Z") && dRoundCut.includes(" Q ") && !/NaN|undefined/.test(dRoundCut), dRoundCut.slice(0, 120))

const dSquareCut = G.path(1440, 34, {
    edge: "top", radius: 0, chamfer: 0,
    cutout: { cx: 720, w: 168, h: 26, gap: 10, depthFrac: 0.92, slant: 0, radius: 0 }
})
ok("Geometry square cutout has zero NaN/undefined",
    dSquareCut.startsWith("M ") && dSquareCut.endsWith(" Z") && !/NaN|undefined/.test(dSquareCut), dSquareCut.slice(0, 120))

// 3. BarGeometry cutout & pill-only metrics
const BG = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/bar/BarGeometry.js"), "utf8"))
    + "\n;Object.assign(BG, { metrics, extent })",
    { BG, Geometry: G, Math, String, Number, Array, Object, Boolean }
)

const mCut = BG.metrics({ shape: "cutout", attach: "floating" }, false, null, false)
ok("BarGeometry cutout metrics", mCut.cutout === true && mCut.pillMode === true && mCut.single === true && mCut.height === 36 && mCut.inset === 10, mCut)

const mPill = BG.metrics({ shape: "pill-only", attach: "floating" }, false, null, false)
ok("BarGeometry pill-only metrics", mPill.pillOnly === true && mPill.pillMode === true && mPill.single === false, mPill)
ok("BarGeometry pill-only extent is 0", BG.extent({ shape: "pill-only" }, "top", mPill, {}) === 0)

// 4. StateValidator bounds
const SV = {}
vm.runInNewContext(
    stripQs(validatorSource())
    + "\n;Object.assign(SV, { checkKey, checkValue })",
    { SV, Math, String, Number, Array, Object, Boolean }
)
ok("StateValidator accepts shape=cutout", !SV.checkValue("layout", "bars.top.shape", "cutout"))
ok("StateValidator accepts shape=pill-only", !SV.checkValue("layout", "bars.top.shape", "pill-only"))
ok("StateValidator rejects bad shape", Boolean(SV.checkValue("layout", "bars.top.shape", "bogus")))
ok("StateValidator rejects holdMs=900", Boolean(SV.checkValue("layout", "activityPill.holdMs", 900)))
ok("StateValidator rejects holdMs=9000", Boolean(SV.checkValue("layout", "activityPill.holdMs", 9000)))
ok("StateValidator accepts holdMs=3000", !SV.checkValue("layout", "activityPill.holdMs", 3000))
const WM = {}
vm.runInNewContext(stripQs(readFileSync(join(root, "services/widgets/WidgetLayoutMath.js"), "utf8")) + "\n;Object.assign(WM, { VIS_STYLES })", { WM })
ok("StateValidator checks the visualiser", !SV.checkValue("layout", "activityPill.visualiser", "storm") && Boolean(SV.checkValue("layout", "activityPill.visualiser", "disco"))
    && !SV.checkValue("layout", "activityPill.visualiserSize", "large") && Boolean(SV.checkValue("layout", "activityPill.visualiserSize", "huge"))
    && WM.VIS_STYLES.every(s => !SV.checkValue("layout", "activityPill.visualiser", s))
    && !SV.checkValue("layout", "activityPill.visualiserStays", false) && Boolean(SV.checkValue("layout", "activityPill.visualiserStays", "yes")))
ok("StateValidator accepts new events and presentation profile",
    !SV.checkValue("layout", "contextProfile", "presentation")
    && !SV.checkValue("layout", "activityPill.enabled", true)
    && !SV.checkValue("layout", "activityPill.events", ["herdr", "recording", "timer", "transfer"]))
ok("StateValidator rejects bad activity event", Boolean(SV.checkValue("layout", "activityPill.events", ["music", "fake"])))
ok("StateValidator checkKey guards undefined where", typeof SV.checkKey("layout", "magneticLean", "bad") === "string")

const SH = {}
vm.runInNewContext(stripQs(readFileSync(join(root, "services/state/StateHelpers.js"), "utf8")) + "\n;Object.assign(SH, { clone, merge, findPinned, pinnedKey, carryPinned, carryGames, normalizeLayout })", { SH, Math, String, Number, Array, Object, Boolean })
const PA = {}
vm.runInNewContext(stripQs(readFileSync(join(root, "services/state/PresetApply.js"), "utf8")) + "\n;Object.assign(PA, { layoutFor })", { PA, H: SH, Math, String, Number, Array, Object, Boolean, JSON })
const preservedLayout = PA.layoutFor({ bars: { top: { shape: "notch" } } }, { contextProfile: "coding", activityPill: { enabled: true, events: ["herdr"] } }, { bars: { top: { shape: "islands" } }, contextProfile: "off", activityPill: { enabled: false, events: ["music"] } })
ok("PresetApply preserves contextProfile & activityPill", preservedLayout.contextProfile === "coding" && preservedLayout.activityPill.enabled === true)

// 5. Static hygiene & line count caps
const pillSrc = readFileSync(join(root, "modules/bar/DynamicPillHost.qml"), "utf8")
const barSrc = readFileSync(join(root, "modules/DynamicBar.qml"), "utf8")
const hyprSrc = readFileSync(join(root, "services/Hypr.qml"), "utf8")
ok("DynamicPillHost <= 350 lines", pillSrc.split("\n").length <= 350, pillSrc.split("\n").length)
ok("DynamicBar <= 720 lines", barSrc.split("\n").length <= 720, barSrc.split("\n").length)
ok("Hypr.qml <= 420 lines", hyprSrc.split("\n").length <= 420, hyprSrc.split("\n").length)
ok("DynamicPillHost has zero hardcoded hex colors", !/#[0-9A-Fa-f]{3,8}\b/.test(pillSrc))
ok("DynamicPillHost has zero literal font.pixelSize", !/font\.pixelSize\s*:\s*\d/.test(pillSrc))
ok("DynamicPillHost uses Theme.fontFeatures", pillSrc.includes("Theme.fontFeatures"))

// 6. Offscreen Quickshell runtime + optional PNG renders
const shotDir = process.env.DYNPILL_SHOT_DIR || ""
const dir = mkdtempSync(join(tmpdir(), "dynpill-check-"))
try {
    const shellDir = join(dir, "shell")
    const rt = join(dir, "rt")
    const st = join(dir, "st")
    mkdirSync(shellDir, { recursive: true })
    mkdirSync(rt, { recursive: true })
    mkdirSync(st, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) {
        symlinkSync(join(root, sub), join(shellDir, sub))
    }

    const sIdle = shotDir ? join(shotDir, "dynpill-cutout-idle.png") : ""
    const sMedia = shotDir ? join(shotDir, "dynpill-cutout-media.png") : ""
    const sExp = shotDir ? join(shotDir, "dynpill-cutout-expanded.png") : ""
    const sOnly = shotDir ? join(shotDir, "dynpill-pill-only.png") : ""

    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.modules.bar
import qs.modules.customizer
import "./modules/bar/ModuleCatalog.js" as Catalog

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }

    FloatingWindow {
        id: stage
        implicitWidth: 1280
        implicitHeight: 220
        visible: true

        Rectangle { anchors.fill: parent; color: Theme.base }
        ContextProfileCard { width: 380; visible: false }

        Item {
            id: stubBar
            width: 1280; height: 220
            property var screen: null
            property string barId: "top"
            property string edge: "top"
            property bool isBottom: false
            property bool isRuler: false
            property bool activeBar: true
            property bool compactPressure: false
            property string shape: "cutout"
            property string attach: "floating"
            property string density: "compact"
            property bool vertical: false
            property string dragKey: ""
            property bool isCutout: shape === "cutout"
            property bool isPillOnly: shape === "pill-only"
            property bool pillMode: isCutout || isPillOnly
            property real barH: 36
            property real inset: 10
            property real rawInset: 10
            property real pad: 10
            property var cfg: ({ center: ["bento", "clock"] })
            property var sideFit: ({ left: 400, right: 400 })
            property var popouts: null
            property string bentoView: ""
            property var bentoPanel: null
            property real bentoAnchorX: 640
            property bool prismRimOn: false
            property point windowOrigin: Qt.point(0, 0)
            readonly property alias contentItem: stubBar
            function resolveModuleSource(k) { return Catalog.resolveModuleSource(k) }
            function toggleBento(v) { bentoView = bentoView ? "" : (v || "home") }
            function openBento(v) { bentoView = v || "home" }

            AdaptiveContainer {
                id: cutBar
                visible: stubBar.isCutout
                barId: "top"
                edge: "top"
                chassisProfile: "island"
                x: stubBar.inset
                y: stubBar.inset
                width: stubBar.width - stubBar.inset * 2
                height: stubBar.barH
                corners: ({ tl: { chamfer: 0, radius: 0 }, tr: { chamfer: 14, radius: 0 }, br: { chamfer: 0, radius: 0 }, bl: { chamfer: 14, radius: 0 } })
                cutout: ({ cx: pill.x + pill.width / 2 - x, w: pill.width, h: pill.height, gap: 10, depthFrac: 0.92, slant: 0.9 })
                WorkspacesModule { bar: stubBar; moduleKey: "top.left.workspaces"; x: 10; anchors.verticalCenter: parent.verticalCenter }
                Row {
                    spacing: 6
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    VolumeModule { bar: stubBar; moduleKey: "top.right.volume" }
                    NetModule { bar: stubBar; moduleKey: "top.right.net"; density: "full" }
                }
            }

            DynamicPillHost {
                id: pill
                bar: stubBar
                active: true
            }
        }

        function snap(path, next) {
            if (!path) { next(); return }
            stubBar.grabToImage(r => { r.saveToFile(path); next() })
        }

        Timer {
            id: tIdle; interval: 450; running: true
            onTriggered: {
                if (pill.mode !== "idle" || pill.centerSection.shown <= 0) {
                    root.fail("expected idle with center modules, mode=" + pill.mode + " shown=" + pill.centerSection.shown)
                    return
                }
                if (cutBar.cutout.w !== pill.width) { root.fail("cutout width mismatch"); return }
                stage.snap("${sIdle}", () => {
                    ActivityService.flash("music", { title: "Digital Love", body: "Daft Punk", force: true }, 4000)
                    tMedia.start()
                })
            }
        }
        Timer {
            id: tMedia; interval: 320
            onTriggered: {
                if (pill.mode !== "media") { root.fail("expected media mode, got " + pill.mode); return }
                stage.snap("${sMedia}", () => { pill.expanded = true; tExp.start() })
            }
        }
        Timer {
            id: tExp; interval: 320
            onTriggered: {
                if (pill.mode !== "expanded" || Math.round(pill.height) !== 152) {
                    root.fail("expected expanded 410x152, got " + pill.mode + " " + pill.width + "x" + pill.height)
                    return
                }
                stage.snap("${sExp}", () => {
                    pill.expanded = false
                    ActivityService.clearTransient()
                    stubBar.shape = "pill-only"
                    tOnly.start()
                })
            }
        }
        Timer {
            id: tOnly; interval: 320
            onTriggered: {
                if (cutBar.visible || !stubBar.isPillOnly || pill.mode !== "idle") {
                    root.fail("pill-only check failed: barVis=" + cutBar.visible + " mode=" + pill.mode)
                    return
                }
                stage.snap("${sOnly}", () => {
                    ActivityService.flash("notify", { app: "CHAMELEON", title: "Test", body: "Notice", force: true }, 1200)
                    tNotify.start()
                })
            }
        }
        Timer {
            id: tNotify; interval: 180
            onTriggered: {
                if (pill.mode !== "notify") { root.fail("expected notify mode, got " + pill.mode); return }
                const saved = ShellState.layout
                const users = Hypr.windowUsers
                const motion = Theme.reducedMotion
                function select(mode) { ShellState.layout = Object.assign({}, saved, { contextProfile: mode }) }
                select("auto")
                if (Hypr.windowUsers !== users + 1) return root.fail("auto demand")
                select("gaming")
                if (!Theme.reducedMotion || pill.mode !== "idle" || Hypr.windowUsers !== users) return root.fail("gaming transition")
                ActivityService.flash("notify", { urgency: "normal" })
                if (pill.mode !== "idle") return root.fail("routine alert leaked")
                ActivityService.flash("notify", { urgency: "critical", title: "Keep" })
                select("off")
                ActivityService.flash("notify", { urgency: "normal", title: "Replace" })
                if (pill.mode !== "notify" || ActivityService.transientTitle !== "Keep") return root.fail("critical alert lost")
                if (Theme.reducedMotion !== motion) return root.fail("motion restore")
                ShellState.layout = saved
                pill.active = false
                tCleanup.start()
            }
        }
        Timer {
            id: tCleanup; interval: 100
            onTriggered: {
                if (ActivityService.users !== 0 || ActivityService.holdPauseUsers !== 0) {
                    root.fail("leaked service users: " + ActivityService.users + " pause=" + ActivityService.holdPauseUsers)
                    return
                }
                console.log("CHECK_OK dynamic-pill")
                Qt.quit()
            }
        }
    }
}
`)

    const env = Object.assign({}, process.env, {
        QT_QPA_PLATFORM: "offscreen",
        XDG_RUNTIME_DIR: rt,
        XDG_STATE_HOME: st,
        HOME: dir
    })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE

    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 20000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l =>
        !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks|brightnessctl)/.test(l)
        && /(WARN|ERROR).*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|WARN scene:/i.test(l)
    )
    ok("offscreen dynamic pill runtime exits 0 with CHECK_OK and zero warnings",
        res.status === 0 && out.includes("CHECK_OK dynamic-pill") && !out.includes("CHECK_FAIL") && bad.length === 0,
        { status: res.status, bad, tail: out.split("\n").slice(-20) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`dynamic-pill-check: ${pass}/${pass} checks passed`)
