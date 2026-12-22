#!/usr/bin/env node
// reactor-check — the Corner Reactor (modules/reactor/): ReactorGeom.js cases, then an offscreen smoke test that mounts
// ReactorContent in a FloatingWindow (PanelWindow has no backend offscreen, so CornerReactor itself is only parse-checked), pins and
// unpins it through ReactorState, follows the skin and corner from layout, and checks the refcounts it holds.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { isNoDesktopWarning, skip } from "./check-env.mjs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (cond, msg) => { if (!cond) { failed++; console.log("FAIL " + msg) } }

// ── pure helpers ──
{
    const src = readFileSync(join(root, "modules/reactor/ReactorGeom.js"), "utf8").replace(/^\.pragma library/m, "")
    const G = {}
    vm.runInNewContext(src + "\n;Object.assign(G, { corner, fmt, pad2, wrap360, ringFraction, tickRing, panelPath, hatchPath, lineAt, lineProgress, resample, kick, ringText, glyphs, BAR_H, dialOffset, barLength, barRect, lagTarget, contentTarget, approach, kickAt, swallowAt, droplet, rippleAmp, energy, slice16, peaks, waveHeights, albumKey, missingAlbums, releaseTag, count, years, SHELF_H, visModes, visIndex, nextVis, armAngle, grooveRadius, SECTIONS, normSections, fitLength, shownSections, playerName, initial, moveSection, smin, scrubStep, onRing })", { G })
    const c = G.corner
    ok(c("bottom-left").left && !c("bottom-left").top, "corner bottom-left")
    ok(!c("bottom-right").left && !c("bottom-right").top, "corner bottom-right")
    ok(c("top-left").left && c("top-left").top, "corner top-left")
    ok(!c("tr").left && c("tr").top && c("tl").left && c("tl").top, "corner short forms")
    ok(c(undefined).left && !c(undefined).top, "corner default")
    ok(G.fmt(0) === "0:00" && G.fmt(65.9) === "1:05" && G.fmt(3725) === "1:02:05" && G.fmt(NaN) === "0:00", "fmt")
    ok(G.wrap360(-10) === 350 && G.wrap360(725) === 5, "wrap360")
    ok(Math.abs(G.ringFraction(0, -1)) < 1e-9 && Math.abs(G.ringFraction(1, 0) - 0.25) < 1e-9 && Math.abs(G.ringFraction(0, 1) - 0.5) < 1e-9, "ringFraction")
    const L = [{ t: 2, text: "a" }, { t: 6, text: "" }, { t: 10, text: "c" }]
    ok(G.lineAt(L, 0) === -1 && G.lineAt(L, 2) === 0 && G.lineAt(L, 7) === 1 && G.lineAt(L, 99) === 2 && G.lineAt([], 3) === -1, "lineAt")
    ok(G.lineProgress(L, 0, 2) === 0 && Math.abs(G.lineProgress(L, 0, 2 + 4 * 0.41) - 0.5) < 1e-9 && G.lineProgress(L, 0, 9) === 1 && G.lineProgress(L, -1, 1) === 0, "lineProgress")
    const r = G.resample([0, 1], 3)
    ok(r.length === 3 && r[0] === 0 && r[1] === 0.5 && r[2] === 1 && G.resample([], 4).every(v => v === 0), "resample")
    ok(G.kick([0.3, 0.6, 0.9, 1]) === 0.6 && G.kick([]) === 0, "kick")
    ok(G.ringText(["AUD.SYS", "", "Song"], 40).length === 40 && G.ringText(["AUD.SYS", "Song"], 40).startsWith("AUD.SYS // SONG // ")
        && G.ringText(["A very long song title that goes on"], 24).length === 24 && G.ringText(["A very long song title that goes on"], 24).endsWith(" … "), "ringText")
    ok((G.tickRing(100, 90, 72, 3, 6, 8).match(/M /g) || []).length === 72, "tickRing count")
    ok(/^M 0 18 L 18 0 .* Z$/.test(G.panelPath(560, 290)) && (G.hatchPath(560).match(/Z/g) || []).length === 7, "panel outline")
    ok(["play", "pause", "prev", "next", "shuffle", "loop"].every(k => G.glyphs[k] && G.glyphs[k].d), "glyphs")
    // tendril bar
    ok(Math.abs(G.dialOffset(22, 75) - 130.75) < 1e-9, "dialOffset")
    ok(G.barLength(undefined, 1920, 200) === 1400 && G.barLength(900, 1920, 200) === 900 && G.barLength(5000, 1280, 200) === 1056 && G.barLength(0, 300, 200) === 240, "barLength")
    const bl = G.barRect(130, 500, 75, true, 1000), br = G.barRect(1790, 500, 75, false, 1000)
    ok(bl.x === 184 && bl.y === 446 && bl.h === 108 && bl.w === 1000 && br.x === 1790 - 54 - 1000, "barRect mirrors")
    ok(G.lagTarget(true, 0.02, 0.03, 0.14) === 0 && G.lagTarget(true, 0.05, 0.03, 0.14) === 1 && G.lagTarget(false, 0.1, 0.03, 0.14) === 1 && G.lagTarget(false, 0.2, 0.03, 0.14) === 0, "lagTarget")
    ok(G.contentTarget(true, 0.9, 0.31, 0, 0.3, 0.045) === 1 && G.contentTarget(true, 0.9, 0.31, 1, 0.3, 0.045) === 0 && G.contentTarget(true, 0.5, 9, 0, 0.3, 0.045) === 1 && G.contentTarget(true, 0.5, 9, 3, 0.3, 0.045) === 0 && G.contentTarget(false, 1, 9, 0, 0.3, 0.045) === 0, "contentTarget stagger")
    ok(G.approach(0, 1, 11, 1) === 1 && Math.abs(G.approach(0, 1, 10, 0.05) - 0.5) < 1e-9, "approach")
    ok(G.kickAt(true, 0, 0.22) === 1 && G.kickAt(true, 0.3, 0.22) === 0 && G.kickAt(false, 0, 0.22) === 0 && G.kickAt(true, 0, 0) === 0, "kick")
    ok(G.swallowAt(false, 0.36, 0.28, 0.44) > 0.99 && G.swallowAt(false, 0.2, 0.28, 0.44) === 0 && G.swallowAt(true, 0.36, 0.28, 0.44) === 0, "swallow")
    ok(G.droplet(10) === 46 && G.droplet(-10) === -18 && G.droplet(0.5) === 14, "droplet")
    ok(G.energy([0, 1]) === 0.5 && G.energy([]) === 0, "energy")
    ok(G.slice16([1, 0.5], 0).length === 16 && G.slice16([1, 0.5], 0)[1] === 0.5 && G.slice16([], 16)[15] === 0, "slice16")
    const pk = G.peaks([1], [0.2], 0.5)
    ok(pk.length === 32 && pk[0] === 0.75 && pk[1] === 0, "peaks decay")
    const wh = G.waveHeights(70, "Song")
    ok(wh.length === 70 && wh.every(v => v >= 0.15 && v <= 1) && G.waveHeights(70, "Song").join() === wh.join() && G.waveHeights(70, "Other").join() !== wh.join(), "waveHeights stable per track")
    ok(G.albumKey("Still Water!") === G.albumKey("still-water"), "albumKey")
    const miss = G.missingAlbums([{ title: "Still Water", year: "2024" }, { title: "Driftglass", year: "2022", type: "EP" }, { title: "Old", year: "2010" }], ["still water"], 1)
    ok(miss.length === 1 && miss[0].title === "Driftglass", "missingAlbums")
    ok(G.releaseTag({ type: "EP", year: "2022" }) === "EP · 2022" && G.releaseTag({ type: "Album" }) === "Album" && G.releaseTag({ type: "Single", year: "2020" }) === "Single · 2020" && G.releaseTag({ type: "ep" }) === "EP" && G.releaseTag({}) === "Album", "releaseTag")
    ok(G.count(1, "song", "songs") === "1 song" && G.count(0, "song", "songs") === "0 songs" && G.count(NaN, "song", "songs") === "0 songs", "count")
    ok(G.years({ begin: "1998-04" }) === "since 1998" && G.years({ begin: "1975", type: "Person" }) === "born 1975" && G.years({ begin: "1998", end: "2009" }) === "1998 to 2009" && G.years(null) === "", "years")
    ok(G.nextVis("dots") === "bars" && G.nextVis("wave") === "dots" && G.visIndex("nope") === 0 && G.visIndex("mirror") === 2, "visualiser modes cycle")
    for (const [px, py] of [[-80, -80], [80, -80]]) {
        for (const prog of [0, 0.5, 1]) {
            const r = G.grooveRadius(80, prog), a = G.armAngle(px, py, 100, r) * Math.PI / 180
            const tx = px + 100 * Math.cos(a), ty = py + 100 * Math.sin(a)
            ok(Math.abs(Math.hypot(tx, ty) - r) < 0.01, "tonearm stylus on the groove " + [px, prog])
        }
    }
    ok(G.grooveRadius(80, 0) > G.grooveRadius(80, 1), "tonearm runs inward")
    // scrub drag: no wrap across 12 o'clock
    ok(G.scrubStep(0.4, 0.45) === 0.45 && G.scrubStep(0.95, 0.03) === 1 && G.scrubStep(0.04, 0.97) === 0 && G.scrubStep(1, 0.2) === 1, "scrubStep holds at the ends")
    ok(G.scrubStep(0.9, 2) === 1 && G.scrubStep(0.1, -1) === 0 && G.scrubStep(NaN, 0.2) === 0.2, "scrubStep clamps")
    ok(G.onRing(55, 55.5, 12) && !G.onRing(30, 55.5, 12) && !G.onRing(70, 55.5, 12), "onRing band")
    ok(JSON.stringify(G.normSections(["vis", "bogus", "vis", "transport"])) === '["vis","transport"]', "sections: unknown and repeated keys dropped")
    ok(G.normSections([]).length === 4 && G.normSections(null).length === 4, "sections: empty falls back to all")
    ok(G.fitLength(["transport", "vis"]) === 110 + 16 + 280 + 130, "fit length for transport + vis")
    ok(G.fitLength(["vis"]) === 480, "fit never gets too short for the settings page")
    ok(G.shownSections(null, G.fitLength(null)).length === 4 && G.shownSections(null, 1400).length === 4, "sections: a full-length bar shows all four")
    ok(G.shownSections(null, 1158).join() === "meta,transport,tabs" && G.shownSections(null, 600).join() === "meta,transport" && G.shownSections(["vis"], 100).join() === "vis", "sections: what doesn't fit goes, visualiser first, never the last one")
    ok(G.playerName("Music Player Daemon") === "MPD" && G.playerName("Firefox") === "Firefox" && G.playerName("spotify") === "Spotify" && G.playerName(undefined) === "", "playerName")
    ok(G.initial("(élan)") === "É" && G.initial("🌊 夜") === "夜" && G.initial("99 Luft") === "9" && G.initial("…") === "♪" && G.initial("") === "♪", "initial letter of a title")
    ok(G.fitLength(G.SECTIONS) > G.fitLength(["transport"]), "fit grows with sections")
    ok(JSON.stringify(G.moveSection(["a", "b", "c"], "c", -1)) === '["a","c","b"]' && JSON.stringify(G.moveSection(["a", "b"], "a", -1)) === '["a","b"]', "moveSection")
    ok(G.smin(5, 50, 16) === 5 && G.smin(0, 0, 16) < 0, "smooth union")
    if (!failed) console.log("PASS reactor geometry")
}

// ── layout.reactor schema: dial monolith|hud|vinyl, trigger click|hover+click (StateValidator.checkKey) ──
{
    const src = validatorSource().replace(/^\.pragma library/m, "").replace(/^\.import.*$/gm, "")
    const V = {}
    vm.runInNewContext(src + "\n;V.checkKey = checkKey", { V })
    for (const d of ["monolith", "hud", "vinyl"]) ok(V.checkKey("layout", "dial", d, "reactor.dial") === "", "validator accepts reactor.dial " + d)
    ok(V.checkKey("layout", "dial", "orb", "reactor.dial").startsWith("ERR"), "validator rejects an unknown reactor.dial")
    for (const t of ["click", "hover+click"]) ok(V.checkKey("layout", "trigger", t, "reactor.trigger") === "", "validator accepts reactor.trigger " + t)
    ok(V.checkKey("layout", "trigger", "hover", "reactor.trigger").startsWith("ERR"), "validator rejects an unknown reactor.trigger")
    const lay = readFileSync(join(root, "services/state/LayoutState.qml"), "utf8")
    ok(/reactor: \{[^}]*dial: "monolith", trigger: "click"/.test(lay), "layout default: dial monolith, trigger click")
    if (!failed) console.log("PASS reactor schema")
}

// ── CornerReactor: PanelWindow cannot load offscreen; parse it and check its mask / anchors wiring ──
let noQmlformat = false
{
    const qmlformat = "/usr/lib/qt6/bin/qmlformat"
    const p = join(root, "modules/reactor/CornerReactor.qml")
    const r = spawnSync(qmlformat, [p], { encoding: "utf8" })
    if (r.error?.code === "ENOENT") noQmlformat = true
    else ok(r.status === 0, "CornerReactor.qml parse: " + (r.stderr || "").slice(0, 300))
    const t = readFileSync(p, "utf8")
    ok(/mask: Region \{\s*item: content\.dialHit/.test(t) && /item: content\.barHit/.test(t), "CornerReactor mask covers dial + bar only")
    ok(/content\.raised \? WlrLayer\.Top/.test(t), "CornerReactor stays above windows until the bar has folded back")
    ok(/pressable: false/.test(readFileSync(join(root, "modules/reactor/ReactorMonolithDial.qml"), "utf8")) && /enabled: ring\.moving && ring\.pressable/.test(readFileSync(join(root, "components/ArrivalRing.qml"), "utf8")),
        "the Monolith ring leaves clicks to the dial")            // only shows with a GPU: offscreen the ring never takes presses
    ok(/WlrLayer\.Bottom/.test(t) && /exclusiveZone: 0/.test(t), "CornerReactor layer / exclusive zone")
}

// ── offscreen smoke ──
const dir = mkdtempSync(join(tmpdir(), "reactor-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.reactor

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    FloatingWindow {
        implicitWidth: rx.implicitWidth; implicitHeight: rx.implicitHeight; visible: true
        color: "transparent"
        ReactorContent { id: rx; anchors.fill: parent; screenName: "TEST-1"; screenWidth: 1920; hoverEnabled: false }   // the offscreen pointer sits inside
    }
    property int stage: 0
    readonly property string shot: Quickshell.env("REACTOR_SHOT") || ""
    function grab(tag) { if (root.shot) rx.grabToImage(r => r.saveToFile(root.shot + "-" + tag + ".png")) }
    Timer {
        id: tick; interval: 700; running: true; repeat: true
        onTriggered: {
            const s = root.stage++
            if (s === 0) {
                if (!(rx.implicitWidth > 1200 && rx.implicitHeight > 600 && rx.implicitHeight < 700 && rx.r0 === 75)) return root.fail("size " + rx.implicitWidth + "x" + rx.implicitHeight)
                if (MprisService.users < 1) return root.fail("mpris not held")
                if (rx.e !== 0 || rx.barHit.width !== 0) return root.fail("not collapsed at start: e=" + rx.e + " hovered=" + rx.hovered + " pinned=" + rx.pinned)
                if (MpdService.users !== 0 || AudioService.spectrumUsers > 1) return root.fail("bar holds while collapsed: mpd=" + MpdService.users)
                if (rx.raised) return root.fail("the closed dial asks to sit above windows")
                if (!(rx.dialHit.width > 140)) return root.fail("dial hit " + rx.dialHit.width)
                if (rx.dialStyle !== "monolith" || rx.triggerMode !== "click") return root.fail("defaults: dial " + rx.dialStyle + " trigger " + rx.triggerMode)
                root.grab("collapsed")
                rx.scrubFrac = 0.5; rx.scrubbing = true            // a scrub previews on the faces without a player
                if (rx.prog !== 0.5) return root.fail("scrub preview not shown: prog " + rx.prog)
                rx.scrubbing = false
                if (rx.prog !== 0) return root.fail("scrub preview stuck: prog " + rx.prog)
                rx.flash("VOL 50%")
                rx.seekTo(10)                                     // no player: a no-op, never a throw
            } else if (s === 1) {
                ShellState.set("layout", "skin", "cyber")
                ShellState.set("layout", "reactor.corner", "top-right")
                ReactorState.toggle("TEST-1")
            } else if (s === 2) {
                if (!rx.cyber || !rx.glow) return root.fail("cyber skin not followed")
                if (rx.atLeft || !rx.atTop) return root.fail("corner top-right not followed")
                if (!rx.pinned || rx.bar < 0.9 || rx.reach < 0.9) return root.fail("pin did not open the bar: bar=" + rx.bar + " reach=" + rx.reach)
                if (!rx.raised) return root.fail("the open bar doesn't sit above windows")
                if (Math.abs(rx.barHit.width - rx.bw) > rx.bw * 0.05 || !(rx.bw >= 240)) return root.fail("bar hit " + rx.barHit.width + " / " + rx.bw)
                if (rx.atLeft || !(rx.bx + rx.bw < rx.cx)) return root.fail("top-right bar does not grow left of the dial")
                if (LyricsService.users < 1 || MpdService.users < 1) return root.fail("lyrics / mpd not held while open")
                if (!(rx.c0 > 0.5 && rx.c4 > 0.3)) return root.fail("content did not rise in: c0=" + rx.c0 + " c4=" + rx.c4)
                if (!(rx.visRect.width === 130)) return root.fail("visualiser slot " + rx.visRect.width)
                root.grab("open-cyber-tr")
            } else if (s === 3) {
                ShellState.set("layout", "skin", "relay")
                ShellState.set("layout", "reactor.corner", "bottom-left")
            } else if (s === 4) {
                if (!rx.relay || rx.segW !== 2) return root.fail("relay skin not followed")
                root.grab("open-relay-bl")
            } else if (s === 5) {
                ReactorState.toggle("OTHER")                   // another screen: the pin moves away from this one
            } else if (s === 6) {
                if (rx.pinned) return root.fail("pin on another screen still unwinds this one")
                if (rx.e > 0.02 || rx.barHit.width !== 0) return root.fail("did not close: bar=" + rx.bar)
                if (LyricsService.users !== 0 || MpdService.users !== 0) return root.fail("lyrics / mpd still held: " + LyricsService.users + " / " + MpdService.users)
                ShellState.set("layout", "skin", "none")
                ReactorState.toggle("TEST-1")
            } else if (s === 7) {
                if (rx.cyber || rx.relay || rx.glow) return root.fail("default skin")
                root.grab("open-none-bl")
            } else if (s === 8) {
                const h0 = rx.implicitHeight
                rx.openShelf("songs")
                ShellState.set("layout", "reactor.dial", "vinyl")
                ShellState.set("layout", "reactor.visStyle", "bars")
                if (rx.implicitHeight !== h0 || rx.shelfH < 150 || rx.shelfH > rx.shelfMax) return root.fail("the window must not resize for the shelf: " + h0 + " → " + rx.implicitHeight + ", shelf " + rx.shelfH)   // an empty list is the 150 px minimum
            } else if (s === 9) {
                if (rx.shelfKind !== "songs" || rx.shelf < 0.9 || !rx.shelfHit.visible) return root.fail("shelf did not rise: " + rx.shelf)
                if (rx.dialStyle !== "vinyl" || rx.visStyle !== "bars") return root.fail("dial / visualiser style not followed")
                root.grab("shelf-vinyl")
                rx.openShelf("")                              // the open list's own tab closes it
            } else if (s === 10) {
                if (rx.shelfKind !== "" || rx.shelf > 0.01 || rx.shelfHit.visible) return root.fail("shelf did not fold away: " + rx.shelf)
                ShellState.set("layout", "reactor.dial", "hud")
                ShellState.set("layout", "reactor.sections", ["vis", "transport"])
                ShellState.set("layout", "reactor.fit", true)
            } else if (s === 11) {
                if (Math.abs(rx.barLen - 536) > 1) return root.fail("fit length not followed: " + rx.barLen)
                if (rx.visRect.width !== 130 || rx.tabsRect.width !== 0) return root.fail("sections not followed: vis " + rx.visRect.width + " tabs " + rx.tabsRect.width)
                if (!(rx.visRect.x < rx.bx + 120)) return root.fail("vis is not first: " + rx.visRect.x)
                ShellState.set("layout", "reactor.sections", undefined)
                ShellState.set("layout", "reactor.fit", undefined)
                rx.openShelf("artist")
            } else if (s === 12) {
                if (rx.shelfKind !== "artist" || rx.shelf < 0.9 || rx.shelfW < 600) return root.fail("artist page did not open: " + rx.shelf + " w " + rx.shelfW)
                if (rx.tabsRect.width < 300) return root.fail("tabs missing after the sections reset")
                root.grab("artist")
                rx.closeShelf()
                ShellState.set("layout", "reactor.corner", "top-right")
            } else if (s === 13) {
                if (!(rx.tabsRect.x < rx.visRect.x)) return root.fail("right corner: blocks not mirrored (tabs " + rx.tabsRect.x + ", vis " + rx.visRect.x + ")")
                if (rx.shelfX + rx.shelfW > rx.bx + rx.bw - rx.r0 * 0.9 + 0.5 || rx.shelfX < rx.bx) return root.fail("right corner: shelf over the dial or off the bar")
                ShellState.set("layout", "reactor.corner", undefined)
                ShellState.set("layout", "reactor.trigger", "hover+click")
            } else if (s === 14) {
                if (rx.triggerMode !== "hover+click") return root.fail("trigger hover+click not followed: " + rx.triggerMode)
                rx.hovered = true                              // a peek in progress: switching back to click must drop it
                ShellState.set("layout", "reactor.trigger", "click")
            } else if (s === 15) {
                if (rx.triggerMode !== "click" || rx.hovered) return root.fail("trigger click did not drop the peek: " + rx.triggerMode + " hovered=" + rx.hovered)
                ShellState.set("layout", "reactor.dial", "monolith")
            } else if (s === 16) {
                if (rx.dialStyle !== "monolith") return root.fail("dial monolith not followed")
                root.grab("monolith")
                ShellState.set("layout", "reactor.trigger", undefined)
                ShellState.set("layout", "reactor.dial", undefined)
            } else {
                ReactorState.unpin()
                console.log("CHECK_OK reactor")
                Qt.quit()
            }
        }
    }
}
`)
    const env = Object.assign({}, process.env, { REACTOR_SHOT: process.env.REACTOR_SHOT || "" }, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 30000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop)|ERROR|WARN scene:|qml:.*(Error|undefined)/i.test(l))
    const pass = out.includes("CHECK_OK reactor") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL reactor smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-30) }, null, 1)) }
    else console.log("PASS reactor smoke")
    if (process.env.REACTOR_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
if (failed) process.exit(1)
if (noQmlformat) skip("CornerReactor.qml parse: needs qmlformat (Qt 6 declarative tools), which is not installed; the other cases passed")
