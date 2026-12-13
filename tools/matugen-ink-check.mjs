#!/usr/bin/env node
// matugen-ink-check — status ink (accentNominal / accentWarning) stays readable on the chassis
// (bd chameleon-9tv.2; docs/reviews/chameleon-widgets-audit.md). Renders matugen/chameleon.json with a
// hook-free temporary Matugen config into a temp dir (no post hooks, no other templates, isolated HOME),
// for several seed colours, and checks WCAG contrast against chassisElevated and chassisBase;
// also kitty.conf ANSI green/yellow against the kitty background.
// Never touches live colours. Run: node tools/matugen-ink-check.mjs  (exit 1 on failure, 3 if matugen is missing)
import { readFileSync, writeFileSync, mkdtempSync, rmSync, mkdirSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
if (spawnSync("matugen", ["--version"]).status !== 0) { console.error("[!] matugen not found (install matugen)"); process.exit(3) }

const lin = c => { c /= 255; return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4) }
const lum = hex => { const n = parseInt(hex.replace("#", "").slice(-6), 16); return 0.2126 * lin(n >> 16 & 255) + 0.7152 * lin(n >> 8 & 255) + 0.0722 * lin(n & 255) }
const ratio = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }

const seeds = ["#4a6cff", "#ff5a36", "#2fbf71", "#b05cff", "#d8c8a8"]
const MIN = 4.5   // WCAG AA, small text (status labels are Theme.sizeXs..sizeSm)
const dir = mkdtempSync(join(tmpdir(), "cham-matugen-ink-"))
let fails = 0
try {
    mkdirSync(join(dir, "home"))
    const out = join(dir, "chameleon.json"), kout = join(dir, "kitty.conf"), hout = join(dir, "hypr-colors.lua"), cfg = join(dir, "config.toml")
    writeFileSync(cfg, [
        "[config]", "reload_apps = false", "",
        "[templates.chameleon]",
        "input_path = " + JSON.stringify(join(root, "matugen/chameleon.json")),
        "output_path = " + JSON.stringify(out), "",
        "[templates.hypr]",
        "input_path = " + JSON.stringify(join(root, "matugen/hypr-colors.lua")),
        "output_path = " + JSON.stringify(hout), "",
        "[templates.kitty]",
        "input_path = " + JSON.stringify(join(root, "matugen/kitty.conf")),
        "output_path = " + JSON.stringify(kout), ""].join("\n"))
    for (const seed of seeds) {
        const r = spawnSync("matugen", ["-c", cfg, "-m", "dark", "-q", "color", "hex", seed],
            { env: { ...process.env, HOME: join(dir, "home"), XDG_CONFIG_HOME: join(dir, "home/.config"), XDG_CACHE_HOME: join(dir, "home/.cache") }, encoding: "utf8" })
        if (r.status !== 0) { fails++; console.log("FAIL matugen " + seed + ": " + (r.stderr || r.stdout).trim()); continue }
        const t = JSON.parse(readFileSync(out, "utf8"))
        if (t.accentNominal !== "#B8FF2C" || t.accentWarning !== "#FFB800") {
            fails++; console.log("FAIL " + seed + " status hues changed")
        }
        for (const ink of ["textPrimary", "textMuted", "accentSignal", "accentNominal", "accentWarning"]) for (const bg of ["chassisElevated", "chassisSurface", "chassisBase"]) {
            const v = ratio(t[ink], t[bg])
            if (v < MIN) { fails++; console.log("FAIL " + seed + " " + ink + " " + t[ink] + " on " + bg + " " + t[bg] + ": " + v.toFixed(2) + ":1") }
        }
        // WF-14: window groups use theme roles (Hyprland's default group colours are amber, the fault hue) and mono type
        const hy = readFileSync(hout, "utf8")
        for (const key of ["group", "groupbar", "border_active", "border_inactive", "text_color", "font_family"])
            if (!new RegExp("\\b" + key + "\\b").test(hy)) { fails++; console.log("FAIL " + seed + " hypr-colors.lua lacks " + key) }
        if (/66ffff00|66777700/i.test(hy)) { fails++; console.log("FAIL " + seed + " hypr-colors.lua keeps Hyprland's amber group default") }
        // All ANSI text colors besides the deliberately dark black must be legible on the terminal background.
        const k = {}
        for (const line of readFileSync(kout, "utf8").split("\n")) { const m = line.match(/^(\w+)\s+(#[0-9a-fA-F]{6})/); if (m) k[m[1]] = m[2] }
        if (k.background !== t.chassisBase || k.cursor !== t.accentSignal || new Set(Array.from({ length: 16 }, (_, i) => k["color" + i])).size !== 16) {
            fails++; console.log("FAIL " + seed + " Kitty palette mismatch or duplicate ANSI color")
        }
        for (const i of Array.from({ length: 15 }, (_, j) => j + 1)) {
            const c = "color" + i
            const v = ratio(k[c], k.background)
            if (v < MIN) { fails++; console.log("FAIL " + seed + " kitty " + c + " " + k[c] + " on " + k.background + ": " + v.toFixed(2) + ":1") }
        }
    }
} finally { rmSync(dir, { recursive: true, force: true }) }
console.log(fails ? fails + " failing" : "palette text and accents >= " + MIN + ":1 on chassis for " + seeds.length + " seeds")
process.exit(fails ? 1 : 0)
