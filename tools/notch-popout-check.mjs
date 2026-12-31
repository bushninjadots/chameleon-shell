#!/usr/bin/env node
// notch-popout-check — how a popout meets a notch (modules/island/BarPopoutMath.js): a panel swallows the notch only when
// it cannot hang from the notch's flat bottom; otherwise it centres on its module, clear of both slopes.
// Regression: Bryce's 980 px notch stretched the 360 px clock panel to ~1000 px, centred on the notch, slopes in its top.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";

const root = fileURLToPath(new URL("..", import.meta.url));
const src = readFileSync(join(root, "modules/island/BarPopoutMath.js"), "utf8").replace(/^\.pragma library\s*/m, "").replace(/^\.import .*$/mg, "");
const M = runInNewContext(src + "\n;({ notchAt, centralNotch, notchSwallows, centerOnNotchFlat, centerOnPill })", { Math, Number, isFinite, CC: {} });
let failed = 0;
const ok = (c, name, extra) => { if (c) console.log("PASS " + name); else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra))) } };

const wide = [{ edge: "bottom", pos: 0.5, width: 980, depth: 8, slope: 72 }];
const n = M.notchAt(wide, 0, 1920, 925);
ok(n && n.cx === 960 && n.flatX1 === 542 && n.flatX2 === 1378 && n.depth === 8, "notchAt reports the flat bottom and live depth", n);
ok(!M.notchSwallows(n, 925, 360, 14), "a 360 px panel under a module on a 980 px notch's flat does not swallow it");
const cx = M.centerOnNotchFlat(n, 925, 360, 14);
ok(cx === 925, "the panel centres on its module, not on the notch", cx);
const edge = M.centerOnNotchFlat(n, 560, 360, 14);
ok(edge - 180 - 14 >= 542, "a module near a slope keeps its panel (and flares) off the slope", edge);
ok(M.notchSwallows(n, 500, 360, 14), "a module on the slope swallows the notch");
const bay = M.notchAt([{ edge: "bottom", pos: 0.5, width: 260, depth: 24, slope: 24 }], 0, 1920, 960);
ok(M.notchSwallows(bay, 960, 360, 14), "a small bay still swallows: the panel is wider than its flat bottom");
ok(M.centralNotch(wide, 0, 1920).flatX1 === 542, "centralNotch carries the same notch info");
ok(M.centerOnPill(960, 800, 40, 1000, 360, 14) === 1000, "on a wide pill a panel opens under its own button");
const end = M.centerOnPill(960, 800, 40, 1330, 360, 14);
ok(end < 1330 && end + 180 + 14 <= 1340, "a button at the pill's end keeps its panel off the round end", end);
ok(M.centerOnPill(960, 300, 40, 1040, 360, 14) === 960, "a pill narrower than the panel opens it in its middle");

console.log(failed ? "notch-popout-check: " + failed + " FAILED" : "notch-popout-check: all passed");
process.exit(failed ? 1 : 0);
