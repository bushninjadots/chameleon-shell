#!/usr/bin/env node
// module-style-check — services/state/ModuleStyle.js: tier lookup, scope writes, override detection, clear and reset.
// Pure Node. Also checks the validator accepts section tiers (geometry.bars.<bar>.sections.<section>).
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url));
const load = rel => runInNewContext((/StateValidator/.test(rel) ? validatorSource() : readFileSync(join(root, rel), "utf8")).replace(/^\.pragma library\s*/m, "") + "\nthis");
const M = load("services/state/ModuleStyle.js");
const V = load("services/state/StateValidator.js");
let failed = 0;
const ok = (cond, name, extra) => {
    if (cond) console.log("PASS " + name);
    else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra))); }
};
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const clone = o => JSON.parse(JSON.stringify(o));

const G0 = { global: { fill: "solid", border: "hairline", borderSize: 1, cornerRadius: 4, chamferSize: 0 }, bars: { top: {}, bottom: {} } };
const L0 = {
    bars: { top: { left: ["workspaces"], center: ["clock"], right: ["net", "volume"], notches: [{ modules: ["herdr"] }] },
            left: { top: ["settings"], center: [], bottom: [] } },
    corners: { tl: ["tray"] },
    moduleOverrides: { "top.right.net": { border: "glow", split: true }, "top.left.workspaces": { workspaceStyle: "pills" } }
};

// 1. lookup walks module -> section -> bar -> global
{
    const G = clone(G0), L = clone(L0)
    G.bars.top.borderSize = 2
    G.bars.top.sections = { right: { border: "dashed" } }
    ok(same(M.lookup(G, L, "top", "top.right.net", "border"), { value: "glow", source: "module" }), "module tier wins");
    ok(same(M.lookup(G, L, "top", "top.right.volume", "border"), { value: "dashed", source: "section" }), "section tier under module");
    ok(same(M.lookup(G, L, "top", "top.left.workspaces", "borderSize"), { value: 2, source: "bar" }), "bar tier under section");
    ok(same(M.lookup(G, L, "top", "top.left.workspaces", "border"), { value: "hairline", source: "global" }), "global fallback");
    ok(M.source(G, L, "corner", "corner.tl.tray", "borderSize") === "bar", "corners read the top bar profile");
    ok(M.sectionOf("corner.tl.tray") === "" && M.sectionOf("top.notch0.herdr") === "notch0" && M.sectionOf("") === "", "sectionOf");
}

// 2. scope membership
{
    const all = M.modulesIn(L0, { kind: "all" }).map(m => m.mk)
    ok(same(all, ["top.left.workspaces", "top.center.clock", "top.right.net", "top.right.volume", "top.notch0.herdr", "left.top.settings", "corner.tl.tray"]), "all scope lists every placed module", all);
    ok(same(M.modulesIn(L0, { kind: "section", barId: "top", section: "right" }).map(m => m.mk), ["top.right.net", "top.right.volume"]), "section scope");
    ok(M.modulesIn(L0, { kind: "bar", barId: "left" }).length === 1, "vertical bar scope");
}

// 3. scope writes land on the scope's own tier only
{
    let G = clone(G0), L = clone(L0)
    let r = M.apply(G, L, { kind: "all" }, { border: "accent", borderSize: 2 })
    ok(r.geometry && !r.layout && G.global.border === "accent" && G.global.borderSize === 2, "all writes global");
    ok(same(L, L0), "all scope leaves module overrides alone");
    r = M.apply(G, L, { kind: "bar", barId: "bottom" }, { fill: "glass" })
    ok(G.bars.bottom.fill === "glass" && G.global.fill === "solid", "bar scope writes the bar profile");
    r = M.apply(G, L, { kind: "section", barId: "top", section: "right" }, { borderColor: "signal" })
    ok(G.bars.top.sections.right.borderColor === "signal", "section scope writes the section tier");
    ok(M.value(G, L, "top", "top.right.volume", "borderColor") === "signal" && M.value(G, L, "top", "top.left.workspaces", "borderColor") === undefined, "section write reaches only its section");
    r = M.apply(G, L, { kind: "section", barId: "top", section: "right" }, { borderColor: undefined })
    ok(G.bars.top.sections === undefined, "unsetting the last section key prunes the tier");
    r = M.apply(G, L, { kind: "selected", modules: ["top.center.clock", "top.right.net"] }, { cornerRadius: 999 })
    ok(r.layout && !r.geometry && L.moduleOverrides["top.center.clock"].cornerRadius === 999 && L.moduleOverrides["top.right.net"].split === true, "selected writes module values and keeps options");
    r = M.apply(G, L, { kind: "all" }, { border: "accent", bogus: 1 })
    ok(!r.geometry && G.global.bogus === undefined, "unchanged or unknown keys write nothing");
}

// 4. override detection
{
    const G = clone(G0), L = clone(L0)
    G.bars.top.border = "glow"; G.bars.top.sections = { left: { fill: "none" } }
    const o = M.overrides(G, L, { kind: "all" })
    ok(same(o.modules, [{ mk: "top.right.net", keys: ["border"] }]), "module overrides found, option keys ignored", o.modules);
    ok(o.tiers.length === 2 && o.count === 3, "bar and section tiers count as overrides under all", o.tiers);
    const ob = M.overrides(G, L, { kind: "bar", barId: "top" })
    ok(ob.count === 2 && ob.tiers[0].tier === "section", "bar scope: its own profile is not an override");
    ok(M.overrides(G, L, { kind: "bar", barId: "top" }, ["borderSize"]).count === 0, "key filter");
    const os = M.overrides(G, L, { kind: "selected", modules: ["top.right.net", "top.right.volume"] })
    ok(os.count === 1 && os.tiers.length === 0 && os.modules[0].mk === "top.right.net", "selected scope lists its own styled modules", os);
}

// 5. clear and reset
{
    let G = clone(G0), L = clone(L0)
    G.bars.top.border = "glow"; G.bars.top.sections = { left: { fill: "none" } }
    const r = M.clearOverrides(G, L, { kind: "all" })
    ok(r.geometry && r.layout && M.overrides(G, L, { kind: "all" }).count === 0, "clear removes every override in scope");
    ok(G.bars.top.sections === undefined && L.moduleOverrides["top.right.net"].split === true && L.moduleOverrides["top.right.net"].border === undefined, "clear keeps placement options");
    ok(same(L.moduleOverrides["top.left.workspaces"], { workspaceStyle: "pills" }), "clear leaves non-style overrides");
    G = clone(G0); L = clone(L0)
    L.moduleOverrides["top.center.clock"] = { fill: "none" }
    ok(M.resetModule(L, "top.center.clock") && L.moduleOverrides["top.center.clock"] === undefined, "reset drops an emptied override");
    ok(M.resetModule(L, "top.right.net") && same(L.moduleOverrides["top.right.net"], { split: true }), "reset keeps options");
    ok(!M.resetModule(L, "top.right.volume"), "reset of an unstyled module is a no-op");
    ok(same(M.styleKeysOf(L0, "top.right.net"), ["border"]), "styleKeysOf");
}

// 6. the validator accepts section tiers and still checks their values
{
    const G = clone(G0); G.bars.top.sections = { right: { border: "glow", borderSize: 2 } }
    ok(V.checkDocument("geometry", G, G0) === "", "section tier passes checkDocument", V.checkDocument("geometry", G, G0));
    G.bars.top.sections.right.border = "zigzag"
    ok(V.checkDocument("geometry", G, G0) !== "", "bad section value is rejected");
}

console.log(failed ? "module-style-check: " + failed + " FAILED" : "module-style-check: all passed");
process.exit(failed ? 1 : 0);
