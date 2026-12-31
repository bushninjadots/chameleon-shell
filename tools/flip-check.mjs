#!/usr/bin/env node
// flip-check — components/Flip.js (letter-flip text + glitch clock modes, kept from the Neon Noir rail) through vm,
// and the wiring that makes them classic-bar parts: the WINDOW TITLE module, clockStyle "glitch", workspaceStyle "sectors".
import { readFileSync, existsSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const src = p => readFileSync(join(root, p), "utf8")
let failed = 0
const ok = (name, cond, info) => { if (cond) console.log("PASS " + name); else { failed++; console.log("FAIL " + name, info === undefined ? "" : JSON.stringify(info)) } }

const F = {}
vm.runInNewContext(src("components/Flip.js").replace(/^\.pragma library\s*/, "") + "\n;Object.assign(out, { GLYPHS, pad2, decodeMs, decodeFrame, clockParts })", { out: F })
ok("decode length", F.decodeMs("ABCD") === 4 * 22 + 160)
ok("frame 0 keeps length and spaces", (() => { const f = F.decodeFrame("AB CD", 0, () => 0); return f.length === 5 && f[2] === " " && f[0] === F.GLYPHS[0] })())
ok("frame at the end is the text", F.decodeFrame("KITTY :: zsh", F.decodeMs("KITTY :: zsh"), Math.random) === "KITTY :: zsh")
const d = new Date(2026, 11, 5, 9, 7, 3)
const p0 = F.clockParts(0, d, 0), p1 = F.clockParts(1, d, 3725), p2 = F.clockParts(2, d, 0)
ok("time mode", p0.t === "09:07" && p0.s === "03" && p0.d === "2026.339", p0)
ok("uptime mode", p1.t === "01:02" && p1.s === "05" && p1.d === "UPTIME", p1)
ok("hex epoch mode", p2.t === Math.floor(d.getTime() / 1000).toString(16).toUpperCase() && p2.d === "EPOCH/16", p2)

ok("Neon Noir rail removed", !existsSync(join(root, "modules/cyber")))
ok("components exist", ["FlipDecoder", "FlipText", "GlitchClock", "SectorTabs"].every(n => existsSync(join(root, "components/" + n + ".qml"))))
const cat = src("modules/bar/ModuleCatalog.js")
ok("WINDOW TITLE is a bar module", /title: "WINDOW TITLE"/.test(cat) && /title: "bar\/TitleModule.qml"/.test(cat))
ok("title letter-flips", /FlipText \{[\s\S]*value: root\.label/.test(src("modules/bar/TitleModule.qml")))
ok("clock has the glitch style", /clockStyle"\) \|\| ""\) === "glitch"/.test(src("modules/bar/ClockModule.qml")) && /GlitchClock \{/.test(src("modules/bar/ClockModule.qml")))
ok("workspaces have the sectors style", /wsStyle === "sectors"/.test(src("modules/bar/WorkspacesModule.qml")) && /SectorTabs \{/.test(src("modules/bar/WorkspacesModule.qml")))
ok("validator accepts sectors", /workspaceStyle: \["pills", "chevrons", "sectors"\]/.test(src("services/state/StateValidator.js")))
const insp = src("modules/editor/ModuleInspector.qml")
const options = src("modules/customizer/ModuleOptions.qml")
ok("inspector offers Sectors and Glitch",
   /ModuleOptions \{/.test(insp) && /v: "sectors"/.test(options) && /"workspaceStyle"/.test(options)
   && /v: "glitch"/.test(options) && /"clockStyle"/.test(options))
const nn = JSON.parse(src("presets/neon-noir.json"))
ok("Neon Noir is a classic-bar look with the parts", nn.layout.barStyle === "classic" && nn.layout.bars.bottom.enabled === true
   && nn.layout.bars.bottom.notches[0].modules.includes("title") && nn.layout.moduleOverrides["bottom.left.workspaces"] === undefined && nn.geometry.global.buttonStyle === "light"
   && nn.layout.moduleOverrides["bottom.notch0.clock"].clockStyle === "glitch" && !nn.theme.fonts && nn.theme.lockPalette === true)
ok("saved cyber state migrates to the Neon Noir look", /L\.barStyle === "cyber"\) \{ ShellState\.applyPreset\("neon-noir"\)/.test(src("modules/RemovedLooksGuard.qml")))
ok("Inkwell sits under windows while closed, 150 px", /player\.raised \? WlrLayer\.Top : WlrLayer\.Bottom/.test(src("modules/inkwell/InkwellWindow.qml")) && /restRadius\(size\) \{ return clamp\(Number\(size\) \|\| 150/.test(src("modules/inkwell/Inkwell.js")))
process.exit(failed ? 1 : 0)
