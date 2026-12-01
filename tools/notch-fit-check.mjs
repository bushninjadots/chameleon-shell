#!/usr/bin/env node
// Notch content-fit regression, no compositor needed. Loads modules/bar/NotchFit.js (a QML library) by stripping
// its .pragma line, then exercises the geometry the bar uses for the content row.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const src = fs.readFileSync(path.join(here, "../modules/bar/NotchFit.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const F = new Function(src + "\nreturn { bay, effective, content, fittedKeys, plateBays };")();

let failed = 0;
function ok(cond, name, extra) {
    if (cond) console.log("ok   " + name);
    else { failed++; console.log("FAIL " + name + (extra ? " :: " + extra : "")); }
}
function near(a, b, eps = 0.51) { return Math.abs(a - b) <= eps; }

const BAR = 30, CONTENT_H = 20;

// 1. compact bay: 12 px is the floor, 13 px keeps a whole readout row
const shallow = F.content({ pos: .5, width: 120, depth: 13, slope: 20 }, 922, BAR, 400, CONTENT_H, false);
ok(shallow.visible, "120x13 stays visible as a compact row");
ok(shallow.compact, "120x13 reports compact");
ok(shallow.height <= 11.01, "120x13 clamps the row to the 10 px band", String(shallow.height));
ok(shallow.width <= shallow.innerWidth + .01, "shallow width never exceeds inner width");
const tooShallow = F.content({ pos: .5, width: 120, depth: 10, slope: 20 }, 922, BAR, 400, CONTENT_H, false);
ok(!tooShallow.visible, "below 12 px there is no honest row");

// 2. 340x22 fits a single module row and stays inside the shoulders
const normal = F.content({ pos: .5, width: 340, depth: 22, slope: 20 }, 922, BAR, 220, CONTENT_H, false);
ok(normal.visible, "340x22 shows content");
ok(normal.x >= normal.innerLeft - .01 && normal.x + normal.width <= normal.innerRight + .01,
   "340x22 content is inside the shoulder inset", JSON.stringify(normal));
ok(near(normal.y, BAR, 1), "top content sits at the bar baseline", String(normal.y));
ok(!normal.overflow, "340x22 does not mark overflow for 220px content");

// 3. crowded 160x14: compact clamp while closed, whole modules fitted
const closedCrowd = F.content({ pos: .5, width: 160, depth: 14, slope: 20 }, 922, BAR, 500, CONTENT_H, false);
ok(closedCrowd.visible && closedCrowd.compact, "160x14 shows a compact row while closed");
const ext = F.effective([{ pos: .5, width: 160, depth: 14, slope: 20 }], 1, "extend", 22, 140);
const openCrowd = F.content(ext[0], 922, BAR, 500, CONTENT_H, false);
ok(openCrowd.visible, "extended 300x36 shows the row");
ok(openCrowd.width <= openCrowd.innerWidth + .01, "extended crowded row is clamped to the bay");
ok(openCrowd.overflow, "extended crowded row reports overflow");
ok(openCrowd.x >= openCrowd.innerLeft - .01 && openCrowd.x + openCrowd.width <= openCrowd.innerRight + .01,
   "extended crowded row is inside the shoulders", JSON.stringify(openCrowd));

// 4. bottom edge mirrors the top baseline budget
const bottom = F.content({ pos: .5, width: 340, depth: 22, slope: 20 }, 922, BAR, 220, CONTENT_H, true);
ok(bottom.visible, "bottom bay shows content");
ok(bottom.y >= 0 && bottom.y + CONTENT_H <= 22 + .01, "bottom content stays inside the upward bay", String(bottom.y));
ok(bottom.y < BAR, "bottom content is mirrored above the bar row", String(bottom.y));

// 5. absolute positions and slope clamping
const abs = F.bay({ pos: 400, width: 200, depth: 24, slope: 999, radius: 3 }, 922);
ok(abs.x0 === 300 && abs.x1 === 500, "absolute pos resolves around 400", JSON.stringify(abs));
ok(abs.slope <= abs.width * 0.45 + .01, "slope is clamped to 45% of the bay", String(abs.slope));

// 6. effective interpolation is monotonic and never negative
for (const beh of ["fold-in", "fold-away", "extend"]) {
    const a = F.effective([{ pos: .5, width: 260, depth: 24, slope: 24 }], 0, beh, 22, 140)[0];
    const b = F.effective([{ pos: .5, width: 260, depth: 24, slope: 24 }], 1, beh, 22, 140)[0];
    ok(a.depth >= 0 && b.depth >= 0 && b.width >= 0, beh + " keeps non-negative geometry");
    if (beh === "extend") ok(b.depth > a.depth && b.width > a.width, "extend grows depth and width");
    if (beh === "fold-in") ok(b.depth > a.depth, "fold-in grows from folded to open");
    if (beh === "fold-away") ok(b.depth < a.depth, "fold-away shrinks from open to folded");
}

// 7. whole-module fit: 300x16 preset bays keep both CPU and MEM; crowded lists hide whole modules
const preset = F.content({ pos: .5, width: 300, depth: 16, slope: 16 }, 922, BAR, 240, CONTENT_H, false);
ok(preset.visible && preset.compact, "300x16 preset bay is visible/compact");
const two = F.fittedKeys(["cpumeter", "memmeter"], { cpumeter: 110, memmeter: 110 }, preset.innerWidth, 6, 0, 44);
ok(two.length === 2, "300x16 fits cpumeter+memmeter", JSON.stringify({ inner: preset.innerWidth, fit: two }));
const seven = ["a", "b", "c", "d", "e", "f", "g"];
const widths = { a: 90, b: 90, c: 90, d: 90, e: 90, f: 90, g: 90 };
const some = F.fittedKeys(seven, widths, 300, 10, 18, 44);
ok(some.length === 2 && seven.length - some.length === 5, "crowded bay keeps whole modules and counts 5 hidden",
   JSON.stringify({ fit: some.length }));
const oversized = F.fittedKeys(["huge"], { huge: 400 }, 200, 10, 0, 44);
ok(oversized.length === 0, "an oversized single module is hidden whole, not sliced");

// 8. explicit extendWidth=0 is preserved (depth-only extension)
const zero = F.effective([{ pos: .5, width: 160, depth: 14, slope: 14 }], 1, "extend", 22, 0)[0];
ok(zero.width === 160 && zero.depth === 36, "extendWidth=0 keeps width and grows depth", JSON.stringify(zero));

// 9. the plate bays are the bar's live bays: same depth/pos, whole copies, edge-filtered
const live = F.effective([{ edge: "bottom", pos: .5, width: 160, depth: 14, slope: 14 }], 1, "extend", 22, 0);
const plate = F.plateBays(live, "bottom");
ok(plate.length === 1 && plate[0].depth === 36 && plate[0].width === 160, "plate bays keep the extended depth",
   JSON.stringify(plate));
const otherEdge = F.plateBays([{ edge: "top", pos: .5, width: 100, depth: 20 }], "bottom");
ok(otherEdge.length === 0, "plate bays filter to the plate edge");
const bottomAll = F.plateBays([{ edge: "top", pos: .5, width: 100, depth: 20 }], "");
ok(bottomAll.length === 1, "bottom plate keeps every bay");
const none = F.plateBays([{ edge: "bottom", pos: .5, width: 0, depth: 20 }], "bottom");
ok(none.length === 0, "plate bays drop zero-width bays");

// 10. the content band never leaves the bay for a spread of widths/slopes
for (const width of [120, 160, 260, 340, 480]) {
    for (const slope of [0, 12, 20, 40]) {
        const n = { pos: .5, width, depth: 30, slope };
        const c = F.content(n, 922, BAR, 300, CONTENT_H, false);
        if (!c.visible) continue;
        if (c.x < c.innerLeft - .01 || c.x + c.width > c.innerRight + .01) {
            failed++;
            console.log("FAIL band containment", width, slope, JSON.stringify(c));
        }
    }
}
ok(true, "band containment sweep completed");

console.log(failed === 0 ? "\nnotch-fit: PASS" : "\nnotch-fit: " + failed + " failure(s)");
process.exit(failed === 0 ? 0 : 1);
