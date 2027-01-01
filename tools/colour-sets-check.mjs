#!/usr/bin/env node
// colour-sets-check — STYLE › COLOUR › Colour set (modules/customizer/ColourSetPicker.qml, presets/colours/*.json):
// the NEON and RELAY sets load, lock the palette and carry fonts over; WALLPAPER restores the tokens from before;
// the Neon Noir preset (kept for its rail, colours and glow borders) no longer sets fonts and reads as the NEON set.
// Static: every set has the full token list, Overcast Relay is gone as a preset, and the Relay glass finish exists.
import { mkdtempSync, rmSync, symlinkSync, writeFileSync, mkdirSync, readFileSync, existsSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { isNoDesktopWarning } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
let failed = 0
const ok = (name, cond, info) => { if (cond) console.log("PASS " + name); else { failed++; console.log("FAIL " + name, info === undefined ? "" : JSON.stringify(info, null, 1)) } }

const keys = ["chassisBase", "chassisSurface", "chassisElevated", "strokeHairline", "textPrimary", "textMuted", "accentSignal", "accentNominal", "accentWarning"]
for (const id of ["neon", "relay"]) {
    const s = JSON.parse(readFileSync(join(root, "presets/colours/" + id + ".json"), "utf8"))
    ok("colour set " + id + " has every token", keys.every(k => /^#[0-9A-F]{6,8}$/i.test(s.tokens[k] || "")) && !!s.name, s)
}
ok("Overcast Relay preset removed", !existsSync(join(root, "presets/overcast-relay.json")))
ok("Neon Noir preset sets no fonts", !JSON.parse(readFileSync(join(root, "presets/neon-noir.json"), "utf8")).theme.fonts)
ok("SHAPE offers the Relay glass finish", /Relay glass/.test(readFileSync(join(root, "modules/customizer/DecalsFxCard.qml"), "utf8")))
ok("COLOUR hosts the colour set picker", /ColourSetPicker \{/.test(readFileSync(join(root, "modules/customizer/ThemeTab.qml"), "utf8")))

const QML = "import QtQuick\nimport QtQuick.Layouts\nimport Quickshell\nimport qs.services\nimport qs.modules.customizer\n\nShellRoot {\n    id: root\n    function fail(m) { console.log(\"CHECK_FAIL \" + m); Qt.quit() }\n    property int step: 0\n    property var before: null\n    FloatingWindow {\n        implicitWidth: 420; implicitHeight: 300; visible: true\n        ColumnLayout { width: 400; ColourSetPicker { id: pick } }\n        Timer {\n            interval: 300; running: true; repeat: true\n            onTriggered: {\n                const w = root\n                const t = () => ShellState.theme\n                if (w.step === 0) {\n                    if (!pick.sets.neon || !pick.sets.relay) return root.fail(\"colour sets not loaded: \" + Object.keys(pick.sets))\n                    if (pick.current !== \"wallpaper\") return root.fail(\"fresh state should be WALLPAPER, got \" + pick.current)\n                    ShellState.set(\"theme\", \"fonts.display\", \"Inter\")\n                    w.before = ShellState.clone(t().tokens)\n                    pick.choose(\"neon\")\n                } else if (w.step === 1) {\n                    if (pick.current !== \"neon\" || !t().lockPalette || t().tokens.accentSignal !== pick.sets.neon.tokens.accentSignal) return root.fail(\"neon not applied: \" + pick.current)\n                    if (t().fonts.display !== \"Inter\") return root.fail(\"fonts not carried over: \" + t().fonts.display)\n                    pick.choose(\"relay\")\n                } else if (w.step === 2) {\n                    if (pick.current !== \"relay\" || t().tokens.chassisBase !== pick.sets.relay.tokens.chassisBase) return root.fail(\"relay not applied\")\n                    pick.choose(\"wallpaper\")\n                } else if (w.step === 3) {\n                    if (pick.current !== \"wallpaper\" || t().lockPalette) return root.fail(\"wallpaper not restored\")\n                    if (JSON.stringify(t().tokens) !== JSON.stringify(w.before)) return root.fail(\"tokens before the sets not restored\")\n                    ShellState.applyPreset(\"neon-noir\")\n                } else if (w.step === 4) {\n                    if (ShellState.layout.barStyle !== \"classic\" || !t().lockPalette) return root.fail(\"neon-noir preset\")\n                    if (t().fonts.ui !== ShellState.defaultOf(\"theme\", \"fonts.ui\")) return root.fail(\"neon-noir still sets its own fonts: \" + t().fonts.ui)\n                    if (pick.current !== \"neon\") return root.fail(\"neon-noir palette should read as the NEON set, got \" + pick.current)\n                    console.log(\"CHECK_OK colour-sets\"); Qt.quit(); return\n                }\n                w.step++\n            }\n        }\n    }\n}\n"
const dir = mkdtempSync(join(tmpdir(), "colour-sets-"))
try {
    const shellDir = join(dir, "shell"), runtimeDir = join(dir, "runtime"), stateDir = join(dir, "state")
    for (const d of [shellDir, runtimeDir, stateDir]) mkdirSync(d, { recursive: true })
    for (const sub of ["services", "components", "modules", "presets", "tools"]) symlinkSync(join(root, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), QML)
    const env = Object.assign({}, process.env, { QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: runtimeDir, XDG_STATE_HOME: stateDir, HOME: dir })
    delete env.WAYLAND_DISPLAY
    delete env.DBUS_SESSION_BUS_ADDRESS
    delete env.HYPRLAND_INSTANCE_SIGNATURE
    const res = spawnSync("quickshell", ["-p", shellDir], { env, encoding: "utf8", timeout: 25000 })
    const out = (res.stdout || "") + "\n" + (res.stderr || "")
    const bad = out.split("\n").filter(l => !isNoDesktopWarning(l) && !/(hyprland socket|HYPRLAND_INSTANCE_SIGNATURE|quickshell\.service\.(pipewire|mpris|notifications|upower)|window masks)/.test(l)
        && /WARN.*(TypeError|ReferenceError|Cannot|Unable|failed|Required property|is not a type|qml)|ERROR|WARN scene:/i.test(l))
    ok("offscreen: neon / relay / wallpaper restore / neon-noir preset, zero warnings", out.includes("CHECK_OK colour-sets") && !out.includes("CHECK_FAIL") && bad.length === 0,
       { status: res.status, bad, tail: out.split("\n").filter(l => /CHECK|WARN|ERROR/.test(l)).slice(-12) })
} finally {
    rmSync(dir, { recursive: true, force: true })
}
process.exit(failed ? 1 : 0)
