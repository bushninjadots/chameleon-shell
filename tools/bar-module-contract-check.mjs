#!/usr/bin/env node
// bar-module-contract-check — registration, placement-key and layout invariants for every bar module.
// Pure Node: loads ModuleCatalog.js directly and checks the live layout + all shipped presets.
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";

const root = fileURLToPath(new URL("..", import.meta.url));
const source = readFileSync(join(root, "modules/bar/ModuleCatalog.js"), "utf8");
const C = runInNewContext(source.replace(/^\.pragma library\s*/m, "") + "\nthis");
let failed = 0;
const ok = (cond, name, extra) => {
    if (cond) console.log("PASS " + name);
    else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra))); }
};
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// 1. One key format: bar sections vs corners
ok(C.keyOf("top", "left", "net") === "top.left.net", "keyOf bar section");
ok(C.keyOf("left", "bottom", "settings") === "left.bottom.settings", "keyOf vertical bar");
ok(C.keyOf("top", "tl", "net") === "corner.tl.net", "keyOf corner ignores bar id");
ok(same(C.parseKey("top.left.net"), { barId: "top", section: "left", key: "net" }), "parseKey bar");
ok(same(C.parseKey("corner.tl.net"), { corner: "tl", section: "tl", key: "net" }), "parseKey corner");
ok(C.parseKey("nonsense") === null, "parseKey rejects short keys");

// 2. Registration: names, registry and files agree
const keys = C.keys().slice();
const reg = Object.keys(C.registry);
const missingReg = keys.filter(k => !C.registry[k]);
const extraReg = reg.filter(k => k !== "expander" && keys.indexOf(k) < 0);
ok(missingReg.length === 0, "every catalogue key has a registry entry", missingReg);
ok(extraReg.length === 0, "every registry key is in the catalogue", extraReg);
const missingFiles = reg.filter(k => !existsSync(join(root, "modules", C.registry[k])));
ok(missingFiles.length === 0, "every registry source file exists", missingFiles);
const unresolved = keys.filter(k => C.resolveModuleSource(k) === "");
ok(unresolved.length === 0, "every catalogue key resolves to a source", unresolved);

// 3. Layout invariants for the live layout and every preset
function layouts() {
    const out = [];
    const live = join(root, "state/layout.json");
    if (existsSync(live)) out.push({ name: "state/layout.json", layout: JSON.parse(readFileSync(live, "utf8")) });
    for (const f of readdirSync(join(root, "presets")).filter(f => f.endsWith(".json")).sort()) {
        const p = JSON.parse(readFileSync(join(root, "presets", f), "utf8"));
        if (p.layout) out.push({ name: "presets/" + f, layout: p.layout });
    }
    return out;
}

for (const { name, layout } of layouts()) {
    const seen = {};
    const dup = [];
    const place = (key, where) => {
        if (seen[key]) dup.push(key + " (" + seen[key] + " + " + where + ")");
        else seen[key] = where;
    };
    const badSource = [];
    const unlocatable = [];
    const badOrientation = [];
    const bars = layout.bars || {};
    for (const barId of ["top", "bottom", "left", "right"]) {
        const bar = bars[barId];
        if (!bar) continue;
        const sections = C.sectionsFor(barId);
        for (const sec of sections) {
            const arr = bar[sec];
            if (arr === undefined) continue;
            if (!Array.isArray(arr)) { badOrientation.push(barId + "." + sec + " is not an array"); continue; }
            for (const key of arr) {
                place(key, barId + "." + sec);
                if (C.resolveModuleSource(key) === "") badSource.push(key);
                if (!C.locate(bar, key, barId)) unlocatable.push(barId + "." + sec + "." + key);
            }
        }
        for (const sec of Object.keys(bar)) {
            if (["enabled", "edge", "mode", "shape", "height", "width", "gapsOut", "islandGap", "exclusiveZone", "notches", "reveal", "notchMotion", "attach", "density", "unused"].indexOf(sec) >= 0) continue;
            if (Array.isArray(bar[sec]) && sections.indexOf(sec) < 0) badOrientation.push(barId + " has section " + sec);
        }
        for (let i = 0; i < (bar.notches || []).length; i++)
            for (const key of ((bar.notches[i] || {}).modules || [])) {
                place(key, barId + ".notch" + i);
                if (C.resolveModuleSource(key) === "") badSource.push(key);
            }
        for (const key of ((bar.notchMotion || {}).modules || [])) {
            if (C.resolveModuleSource(key) === "") badSource.push(key);
        }
    }
    const corners = layout.corners || {};
    for (const cid of C.cornerIds) for (const key of (corners[cid] || [])) {
        place(key, "corner." + cid);
        if (C.resolveModuleSource(key) === "") badSource.push(key);
        const at = C.locateAnywhere(layout, key);
        if (!at || at.corner !== cid) unlocatable.push("corner." + cid + "." + key);
    }
    ok(dup.length === 0, name + ": no module placed twice", dup);
    ok(badSource.length === 0, name + ": every placed module resolves", badSource);
    ok(unlocatable.length === 0, name + ": every placed module is locatable", unlocatable);
    ok(badOrientation.length === 0, name + ": section names match bar orientation", badOrientation);
}

// 4. Rail locate needs the bar id; without it the old API reported every rail module as unused
const rail = { top: ["clock"], center: [], bottom: ["settings"] };
ok(same(C.locate(rail, "settings", "left"), { section: "bottom" }), "locate finds a rail module with barId");
ok(C.locate(rail, "settings") === null, "locate without barId does not scan vertical sections");

// 5. Pinned app policy: cap, dedupe, reject non-strings, defaults
ok(same(C.pinnedApps(null), C.defaultPinnedApps), "pinnedApps defaults when no override");
ok(same(C.pinnedApps({ apps: [] }), []), "pinnedApps keeps an explicit empty list");
ok(same(C.pinnedApps({ apps: ["kitty", "kitty", 7, "", "zen", "a", "b", "c", "d"] }), ["kitty", "zen", "a", "b", "c"]), "pinnedApps dedupes, filters and caps at 5");
ok(C.maxPinnedApps === 5, "maxPinnedApps is 5");

// 6. What every module on the bar owes the person using it (the modules pass of 2026-12)
const mod = f => readFileSync(join(root, "modules/bar", f + ".qml"), "utf8");
const own = { herdr: "opens its own drawer on hover", overview: "numbered cells", workspaces: "numbered cells", tray: "BarTip per icon", pinned: "BarTip per pin" };
const noTip = reg.filter(k => !own[k] && !/^    (tip|readonly property string tip): /m.test(readFileSync(join(root, "modules", C.registry[k]), "utf8")));
ok(noTip.length === 0, "every module says what it is and what its clicks do (Module.tip)", noTip);
ok(["TrayModule", "PinnedAppsModule"].every(f => mod(f).includes("BarTip {")), "tray icons and pins carry their own hint");
ok(!/verticalCenter|horizontalCenter: root.vertical/.test(mod("BarWell").split("Behavior on wellColor")[0]), "BarWell uses positions, not anchors that stick when a rail is recognised late");
ok(/readonly property bool failed: !UpdatesService\.ok/.test(mod("UpdatesModule")), "a failed first update check is a fault, never 0 updates");
ok(/columns: [^\n]*root\.vertical \? 1/.test(mod("PinnedAppsModule")), "pinned apps stack on a side rail");
ok(!/exp\.(openTimer|closeTimer|peekTimer)/.test(mod("ExpanderModule")), "the folding group reaches its timers by id");
ok(mod("ExpanderModule").includes("|| childPanelOpen"), "a panel opened from the folding group keeps the group open");

console.log(failed ? failed + " failing" : "bar module contract: all cases pass");
process.exit(failed ? 1 : 0);
