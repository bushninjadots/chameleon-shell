#!/usr/bin/env node
// Notch content-fit regression, no compositor needed. Loads modules/bar/NotchFit.js (a QML library) by stripping
// its .pragma line, then exercises the geometry the bar uses for the content row.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const src = fs.readFileSync(path.join(here, "../modules/bar/NotchFit.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const F = new Function(src + "\nreturn { bay, effective, withTick, effectiveBay, content, tickerBand, fittedKeys, plateBays };")();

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
const two = F.fittedKeys(["net", "volume"], { net: 110, volume: 110 }, preset.innerWidth, 6, 0, 44);
ok(two.length === 2, "300x16 fits net+volume", JSON.stringify({ inner: preset.innerWidth, fit: two }));
const seven = ["a", "b", "c", "d", "e", "f", "g"];
const widths = { a: 90, b: 90, c: 90, d: 90, e: 90, f: 90, g: 90 };
const some = F.fittedKeys(seven, widths, 300, 10, 18, 44);
ok(some.length === 2 && seven.length - some.length === 5, "crowded bay keeps whole modules and counts 5 hidden",
   JSON.stringify({ fit: some.length }));
const oversized = F.fittedKeys(["huge"], { huge: 400 }, 200, 10, 0, 44);
ok(oversized.length === 0, "an oversized single module is hidden whole, not sliced");
const withFolded = F.fittedKeys(["volume", "drives", "lofi", "shot", "tasks"], { volume: 90, drives: 0, lofi: 0, shot: 90, tasks: 90 }, 300, 12, 0, 44);
ok(withFolded.length === 5, "folded modules (width 0) cost neither room nor a gap", JSON.stringify(withFolded));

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

// 11. notch ticker: a few px deeper and as wide as its line, over any behavior; never shrinks an opened bay
const restN = { pos: .5, width: 280, depth: 16, slope: 16, radius: 10 };
const tStatic = F.effectiveBay(Object.assign({ behavior: "static" }, restN), 0, "static", 22, 140, 0, { p: 1, depth: 8, width: 420 });
ok(tStatic.depth === 24 && tStatic.width === 420, "ticker grows a static bay by its depth and to its width", JSON.stringify(tStatic));
const tNone = F.effectiveBay(restN, 0, "extend", 26, 180, 0, null);
ok(tNone.depth === 16 && tNone.width === 280, "no tick leaves the resting bay alone", JSON.stringify(tNone));
const tOpen = F.effectiveBay(restN, 1, "extend", 26, 180, 0, { p: 1, depth: 8, width: 300 });
ok(tOpen.depth === 42 && tOpen.width === 460, "an opened bay is not shrunk by the ticker", JSON.stringify(tOpen));
const tHalf = F.effectiveBay(restN, 0, "extend", 26, 180, 0, { p: .5, depth: 8, width: 380 });
ok(near(tHalf.depth, 20) && near(tHalf.width, 330), "ticker scales with its progress", JSON.stringify(tHalf));
const tFold = F.effectiveBay(restN, 0, "fold-in", 22, 140, 0, { p: 1, depth: 8, width: 300 });
ok(tFold.depth === 24 && tFold.slope >= 16, "a folded-in bay comes back for the line", JSON.stringify(tFold));
const tBand = F.content(tStatic, 922, BAR, 360, 14, false);
ok(tBand.visible && tBand.height >= 12, "the ticker line gets a visible band", JSON.stringify(tBand));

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

// 12. auto-sized module bays account for radius + extend slope (no +1 feedback collapse)
const wsCW = 210;
for (const beh of ["fold-in", "extend"]) {
    const modBay = F.effectiveBay({ pos: .5, width: 140, depth: 11, slope: 25, radius: 10, behavior: beh, modules: ["workspaces"] }, 1, "static", 22, 140, wsCW, null);
    const modFit = F.content(modBay, 1920, 34, wsCW, 24, false);
    ok(modFit.visible && modFit.innerWidth >= wsCW - 0.01, beh + " auto-sized radius bay fits full module width", JSON.stringify({ w: modBay.width, inner: modFit.innerWidth, cw: wsCW }));
}

// 13. shallow resting bay + totalDepth avoids dead gap, and tickerBand stays clear of occupied resting modules & shoulders
const shallowRest = { pos: .5, width: 280, depth: 11, slope: 25, radius: 10 };
const tShallow = F.withTick(shallowRest, shallowRest, { p: 1, depth: 28, totalDepth: 28, width: 420 });
ok(near(tShallow.depth, 28) && tShallow.width === 420, "shallow bay grows to totalDepth without adding empty rest depth", JSON.stringify(tShallow));
const tbShallow = F.tickerBand(F.bay(tShallow, 1920), 0, 18, 34, 12, false);
const tLive = F.bay(tShallow, 1920);
ok(tbShallow.visible && tbShallow.y === 34 + (28 - 18) / 2 && tbShallow.x >= tLive.x0 + tLive.slope * (23 / 28) + tLive.radius + 11.9, "tickerBand centers cleanly inside shallow shoulder-safe bounds", JSON.stringify(tbShallow));

const deepRest = { pos: .5, width: 320, depth: 24, slope: 25, radius: 10, modules: ["workspaces"] };
const tStacked = F.effectiveBay(deepRest, 0, "extend", 26, 180, 210, { p: 1, depth: 28, totalDepth: 52, width: 460 });
const tStackedBay = F.bay(tStacked, 1920);
const restModBand = F.content(deepRest, 1920, 34, 210, 24, false);
const tbTop = F.tickerBand(tStackedBay, deepRest.depth, 18, 34, 12, false);
ok(tbTop.visible && tbTop.y >= restModBand.y + restModBand.height - 0.01 && tbTop.y >= 34 + deepRest.depth, "top stacked tickerBand sits strictly below resting bay modules", JSON.stringify({ mod: restModBand, tick: tbTop }));
ok(tbTop.x >= tStackedBay.x0 + tStackedBay.slope + tStackedBay.radius && tbTop.x + tbTop.width <= tStackedBay.x1 - tStackedBay.slope - tStackedBay.radius, "top tickerBand clears shoulders + fillet", JSON.stringify(tbTop));

const tbBot = F.tickerBand(tStackedBay, deepRest.depth, 18, 34, 12, true);
const botShift = tStackedBay.depth - deepRest.depth;
ok(tbBot.visible && tbBot.y + tbBot.height <= botShift + 0.01, "bottom stacked tickerBand sits strictly above shifted resting modules", JSON.stringify({ botShift, tick: tbBot }));
ok(tbBot.x >= tStackedBay.x0 + tStackedBay.slope + tStackedBay.radius && tbBot.x + tbBot.width <= tStackedBay.x1 - tStackedBay.slope - tStackedBay.radius, "bottom tickerBand clears shoulders + fillet", JSON.stringify(tbBot));

// the activity pop-up: a second tick on the same bay, with its own rounder corners
const tPair = F.withTick(shallowRest, shallowRest, { p: 1, depth: 0, totalDepth: 60, width: 400, radius: 17, also: { p: 1, depth: 28, totalDepth: 28, width: 460 } });
ok(near(tPair.depth, 60) && tPair.width === 460 && near(tPair.radius, 17), "a bay holds the ticker's line and the activity pop-up", JSON.stringify(tPair));
ok(near(F.withTick(shallowRest, shallowRest, { p: .5, totalDepth: 60, width: 400, radius: 18 }).radius, 14), "the corners round with the growth");
const square = Object.assign({}, shallowRest, { radius: 0 });
ok(!F.withTick(square, square, { p: 1, totalDepth: 60, width: 400, radius: 17 }).radius, "a chamfered notch stays chamfered");

// a model of the shown modules rebuilt them at each refit; half-built ones measured small, and the bar drew without end
const barSrc = fs.readFileSync(new URL("../modules/DynamicBar.qml", import.meta.url), "utf8");
ok(/model: tabWrap\.keys\b/.test(barSrc) && !/model: tabWrap\.shownKeys/.test(barSrc), "a refit hides a module, it does not rebuild them");
console.log(failed === 0 ? "\nnotch-fit: PASS" : "\nnotch-fit: " + failed + " failure(s)");
process.exit(failed === 0 ? 0 : 1);
