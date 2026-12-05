#!/usr/bin/env node
// pen-daybreak-check — the Faultline bar and its event rail (modules/daybreak; the Daybreak variant was removed in the
// pen trim): an offscreen smoke test that mounts DaybreakBarContent on every edge and thickness (the three islands stay
// inside the bar, the tools island hugs the outer edge) and DaybreakInboxContent rails; the rail opens on the bar's side;
// unread / mark read / filter / clear over a fed history; music opens the Hub or pins the corner dial; the peek holds
// and releases the Hypr window list. PEN_DAYBREAK_SHOT=/path.png saves a screenshot of the stage with the rails open.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const shot = process.env.PEN_DAYBREAK_SHOT || ""
let failed = 0

const dir = mkdtempSync(join(tmpdir(), "pen-daybreak-smoke-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const dd of [shellDir, runtimeDir, stateDir]) mkdirSync(dd, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.reactor
import qs.modules.daybreak
import "modules/PenBar.js" as PenBar

ShellRoot {
    id: root
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function feed() {
        const now = Date.now()
        NotificationService.notifications = [
            { id: 901, appName: "Signal", summary: "Ana: build is green", body: "Merged the <b>daybreak</b> port, can you take a look before standup?", urgency: "normal", timestamp: now - 60000, actions: [], dismissed: false, toastActive: false },
            { id: 902, appName: "System", summary: "Battery low", body: "12% remaining. Plug in soon.", urgency: "critical", timestamp: now - 300000, actions: [], dismissed: false, toastActive: false },
            { id: 903, appName: "Calendar", summary: "Design review in 10 minutes", body: "", urgency: "low", timestamp: now - 900000, actions: [], dismissed: false, toastActive: false }
        ]
    }
    Component { id: barComp; DaybreakBarContent {} }
    function inside(c, it, label) {
        if (!it || it.width <= 0 || it.height <= 0) return label + " island empty"
        const p = it.mapToItem(c, 0, 0)
        if (p.x < -0.5 || p.y < -0.5 || p.x + it.width > c.width + 0.5 || p.y + it.height > c.height + 0.5)
            return label + " island outside the bar " + [p.x, p.y, it.width, it.height] + " in " + [c.width, c.height]
        return ""
    }
    // every variant × edge × thickness: build, let it lay out, then measure
    property var made: []
    function buildSweep() {
        for (const variant of ["faultline"]) {
            const L = PenBar.LOOKS[variant]
            for (const edge of ["top", "bottom", "left", "right"]) {
                for (const th of [L.min, L.height, L.max]) {
                    const vertical = edge === "left" || edge === "right"
                    for (const len of vertical ? [324, 1080] : [480, 1600]) {
                        const c = barComp.createObject(sweep, { edge: edge, thickness: th,
                                                                width: vertical ? th : len, height: vertical ? len : th })
                        root.made.push({ c: c, variant: variant, edge: edge, th: th, len: len, vertical: vertical })
                    }
                }
            }
        }
    }
    function checkSweep() {
        for (const m of root.made) {
            const c = m.c, tag = m.variant + "/" + m.edge + "/" + m.th + "/" + m.len
            if (!c.rowFace) return tag + ": no face loaded"
            if (c.vertical !== m.vertical || c.compact !== (m.vertical || m.len < 850) || c.tight !== (m.vertical || m.len < 495)) return tag + ": orientation flags"
            if (m.vertical ? c.implicitWidth !== m.th : c.implicitHeight !== m.th) return tag + ": implicit thickness " + c.implicitWidth + "x" + c.implicitHeight
            if (c.rowFace.width !== c.width || c.rowFace.height !== c.height) return tag + ": face " + c.rowFace.width + "x" + c.rowFace.height
            for (const k of ["hitA", "hitB", "hitC"]) {
                const e = root.inside(c, c[k], tag + " " + k); if (e) return e
            }
            if (m.variant === "faultline" && !m.vertical) {
                const tools = c.hitC.mapToItem(c, 0, 0)
                if (m.edge === "bottom" ? Math.abs(tools.y + c.hitC.height - c.height) > 0.5 : tools.y !== 0) return tag + ": tools island not on the bar's outer edge"
            }
            if (m.variant === "faultline" && m.vertical && c.hitA.width !== m.th) return tag + ": vertical faultline island width " + c.hitA.width
        }
        return ""
    }
    function checkMusic() {
        ShellState.set("layout", "reactor.enabled", false)
        Ui.controlHubOpen = false
        fault.toggleMusic()
        if (!Ui.controlHubOpen || Ui.controlHubView !== "music") return "music with reactor off should open the hub's music panel, got " + Ui.controlHubOpen + "/" + Ui.controlHubView
        if (!fault.musicActive) return "music button not lit while the hub shows music"
        fault.toggleMusic()
        if (Ui.controlHubOpen) return "music again should close the hub"
        fault.toggleHub()
        if (!Ui.controlHubOpen || Ui.controlHubView !== "" || !fault.hubActive) return "system button should open the hub overview"
        fault.toggleHub()
        ShellState.set("layout", "reactor.enabled", true)
        if (!fault.reactorOn) return "reactorOn did not follow layout.reactor.enabled"
        fault.toggleMusic()
        if (!ReactorState.pinned || Ui.controlHubOpen) return "music with reactor on should pin the dial, not open the hub"
        ReactorState.unpin()
        ShellState.set("layout", "reactor.enabled", false)
        return ""
    }
    Component.onCompleted: root.buildSweep()
    FloatingWindow {
        implicitWidth: 1660; implicitHeight: 1080; visible: true
        Item {
            id: stage
            anchors.fill: parent
            Rectangle { anchors.fill: parent; color: Theme.base }
            DaybreakBarContent { id: fault; x: 30; y: 150; width: 1600; height: barH }
            DaybreakBarContent { id: tight; x: 30; y: 84; width: 480; height: barH }
            DaybreakInboxContent { id: card; x: 30; y: 240; width: 520; height: 620 }
            DaybreakInboxContent { id: rail; x: 1110; y: 240; width: 520; height: 820 }
            DaybreakInboxContent { id: railL; x: 460; y: 240; width: 600; height: 620; edge: "left"; visible: false }
            Item { id: sweep; x: 0; y: 0; width: 1; height: 1; visible: false }
        }
        DaybreakPeek { id: peekPop; host: fault }
        Timer {
            interval: 500; running: true
            onTriggered: {
                if (fault.barH !== 76 || fault.edge !== "top" || fault.variant !== "faultline") { root.fail("default PenBar thickness " + fault.barH + " edge " + fault.edge); return }
                const sw = root.checkSweep()
                if (sw) { root.fail(sw); return }
                const mu = root.checkMusic()
                if (mu) { root.fail(mu); return }
                const users0 = Hypr.windowUsers
                fault.hoverWs(2, fault.hitA, true)
                if (fault.peekWs !== 2 || !peekPop.wanted || Hypr.windowUsers !== users0 + 1) { root.fail("peek did not take the window list: " + fault.peekWs + " users " + Hypr.windowUsers); return }
                fault.hoverWs(2, fault.hitA, false)
                if (!(fault.hitA.width > 60 && fault.hitB.width >= 39 && fault.hitC.width > 90 && fault.hitA.width + fault.hitB.width + fault.hitC.width < 600)) {
                    root.fail("faultline mask islands " + fault.hitA.width + "/" + fault.hitB.width + "/" + fault.hitC.width); return }
                if (fault.compact || fault.tight || !tight.tight) { root.fail("compact/tight thresholds"); return }
                root.feed()
                if (DaybreakState.unread !== 3 || fault.unread !== 3) { root.fail("unread after feed " + DaybreakState.unread); return }
                DaybreakState.markRead(903)
                if (DaybreakState.unread !== 2) { root.fail("markRead " + DaybreakState.unread); return }
                rail.filter = "unread"
                if (rail.shown.length !== 2 || card.shown.length !== 3) { root.fail("filter " + rail.shown.length + "/" + card.shown.length); return }
                fault.toggleInbox()
                if (!Ui.notificationsOpen) { root.fail("bell did not open the inbox"); return }
                DaybreakState.closeInbox()
                fault.toggleInbox()
                if (Ui.notificationsOpen) { root.fail("bell reopened the inbox on the closing press"); return }
                card.open = true; rail.open = true; railL.open = true
                step2.start()
            }
        }
        Timer {
            id: step2; interval: 900
            onTriggered: {
                if (card.t < 0.99 || card.panelHit.height !== 620) { root.fail("rail did not open: " + card.t + " h " + card.panelHit.height); return }
                if (rail.panelHit.height !== 820) { root.fail("rail is not full height"); return }
                if (rail.panelHit.x !== 0) { root.fail("top-bar rail should sit on the right"); return }
                if (railL.panelHit.x !== 0 || railL.panelHit.width !== 520 || railL.panelHit.height !== 620) { root.fail("left-bar rail should sit on the left"); return }
                if (fault.peekWs !== -1 || Hypr.windowUsers !== 0) { root.fail("peek did not let go: " + fault.peekWs + " users " + Hypr.windowUsers); return }
                if ("${shot}") stage.grabToImage(r => r.saveToFile("${shot}"))
                step3.start()
            }
        }
        Timer {
            id: step3; interval: 500
            onTriggered: {
                DaybreakState.markAllRead()
                if (DaybreakState.unread !== 0 || rail.shown.length !== 0) { root.fail("markAllRead " + DaybreakState.unread); return }
                DaybreakState.clearAll()
                if (DaybreakState.entries.length !== 0 || card.shown.length !== 0) { root.fail("clearAll"); return }
                card.open = false
                console.log("CHECK_OK pen-daybreak")
                Qt.quit()
            }
        }
    }
}
`)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|Binding loop|undefined)|ERROR|WARN scene:|qml:.*Error/i.test(l))
    const pass = out.includes("CHECK_OK pen-daybreak") && !out.includes("CHECK_FAIL") && bad.length === 0
    if (!pass) { failed++; console.log("FAIL pen-daybreak smoke", JSON.stringify({ status: res.status, bad, tail: out.split("\n").slice(-25) }, null, 1)) }
    else console.log("PASS pen-daybreak smoke")
    if (process.env.PEN_DAYBREAK_VERBOSE) console.log(out.split("\n").filter(l => /WARN|ERROR|CHECK/.test(l)).join("\n"))
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
