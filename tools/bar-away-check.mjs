#!/usr/bin/env node
// Chameleon · tools/bar-away-check.mjs — a bar that hides altogether (reveal.mode "none", modules/bar/BarAway.qml): it is no part
// of the frame, keeps no room free, and every bar has the options for it.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";

const root = fileURLToPath(new URL("..", import.meta.url)), read = p => readFileSync(join(root, p), "utf8");
const src = read("modules/bar/BarGeometry.js").replace(/^\.pragma library\s*/m, "").replace(/^\.import .*$/mg, "");
const B = runInNewContext(src + "\n;({ hidesAway, barFrameMode, sectionPinned })", { Math, Number, isFinite, Object, Array, JSON, Geometry: {} });
let failed = 0;
const ok = (c, name, extra) => { if (c) console.log("PASS " + name); else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra))) } };

const gone = { reveal: { mode: "none" } }, bezel = { mergeBarsWithBezel: true };
ok(B.hidesAway(gone) && !B.hidesAway({}) && !B.hidesAway(undefined) && !B.hidesAway({ reveal: { mode: "center" } }), "only the mode none hides a whole bar");
ok(!B.hidesAway({ mode: "ruler", reveal: { mode: "none" } }), "the ruler strip has nothing to hide");
ok(B.barFrameMode({}, "top", bezel, 12) === "fused" && B.barFrameMode(gone, "top", bezel, 12) === "floating", "a bar that hides leaves the frame");
const wings = Object.assign({ prism: { enabled: true, layout: "wings" } }, gone);
ok(B.barFrameMode(wings, "top", bezel, 4) === "floating" && B.barFrameMode(gone, "right", bezel, 4) === "floating", "prism wings and side bars too");
ok(B.barFrameMode(gone, "top", bezel, 0) === "none", "without a frame there is none to leave");
ok(["left", "center", "right"].every(s => B.sectionPinned("none", s)), "it goes as one piece: no section fades by itself");

const state = read("services/ShellState.qml"), layout = read("services/state/LayoutState.qml");
ok((state.match(/hidesAway\(/g) || []).length === 3, "no room is kept free for it: reserved strip, top and bottom height");
ok((layout.match(/byPointer: true/g) || []).length === 4 && (layout.match(/reach: 8/g) || []).length === 4, "all four bars have the options");
for (const f of ["modules/DynamicBar.qml", "modules/SideRailBar.qml"]) {
    const s = read(f);
    ok(/BarAway \{/.test(s) && /away\.still \? \w+ : away\.mask/.test(s), f + ": takes no clicks while it is away");
}
console.log(failed ? "bar-away-check: " + failed + " FAILED" : "bar-away-check: all passed");
process.exit(failed ? 1 : 0);
