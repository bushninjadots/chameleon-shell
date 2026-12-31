import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";
import { validatorSource } from "./validator-source.mjs"

const source = readFileSync(new URL("../services/state/StateHelpers.js", import.meta.url), "utf8");
const H = runInNewContext(source.replace(/^\.pragma library\s*/m, "") + "\nthis");
const hyprColorSource = readFileSync(new URL("../services/hypr/HyprColor.js", import.meta.url), "utf8");
const HC = runInNewContext(hyprColorSource.replace(/^\.pragma library\s*/m, "") + "\nthis");
let checks = 0;
function eq(actual, expected) {
    assert.deepEqual(JSON.parse(JSON.stringify(actual)), expected);
    checks++;
}

// merge stays recursive; arrays replace
eq(H.merge({ a: { b: 1, c: 2 }, list: [1, 2] }, { a: { c: 3 }, list: [9] }), { a: { b: 1, c: 3 }, list: [9] });
eq(H.clone({ a: [1, { b: 2 }] }), { a: [1, { b: 2 }] });
eq(HC.luaGradient("rgba(ffffffed) rgba(e2e2e58c) 120deg"), {
    colors: ["rgba(ffffffed)", "rgba(e2e2e58c)"], angle: 120
});
eq(HC.luaGradient("rgba(ffffffed)"), "rgba(ffffffed)");
eq(HC.borderGradient(["rgba(ffffffed)", "rgba(e2e2e58c)"], 120, true), {
    colors: ["rgba(ffffffed)", "rgba(e2e2e58c)"], angle: 120
});
eq(HC.borderGradient(["rgba(ffffffed)", "rgba(e2e2e58c)"], 120, false),
    "rgba(ffffffed) rgba(e2e2e58c) 120deg");
const hyprSource = readFileSync(new URL("../services/Hypr.qml", import.meta.url), "utf8");
eq(hyprSource.includes("value = HyprColor.luaGradient(value)"), true);
eq(hyprSource.includes("if (migratedBorderGradient) _reloadAfterSave = true"), true);
const customizerSource = readFileSync(new URL("../modules/RuntimeCustomizer.qml", import.meta.url), "utf8");
eq(customizerSource.includes("Hypr.borderGradient([Hypr.colorRgba(c1, a1)"), true);

// A preset can style the shell without changing the saved wallpaper palette preference.
const themeDefaults = { source: "matugen", matugenPath: "default.json", tokens: { textPrimary: "#FFFFFF" } };
const oldPreset = { source: "static", tokens: { textPrimary: "#EEEEEE" } };
eq(H.mergePresetTheme(themeDefaults, oldPreset, { source: "matugen", matugenPath: "custom.json", matugenScheme: "scheme-vibrant" }),
    { source: "matugen", matugenPath: "custom.json", matugenScheme: "scheme-vibrant", tokens: { textPrimary: "#EEEEEE" } });
eq(H.mergePresetTheme(themeDefaults, {}, { source: "static" }).source, "static");
eq(H.mergePresetTheme(themeDefaults, oldPreset, {}).source, "matugen");

// unset pruning: empty ancestors go, siblings stay
const doc = { moduleOverrides: { top: { right: { settings: { cornerRadius: 0 } } }, keep: { radius: 4 } } };
delete doc.moduleOverrides.top.right.settings.cornerRadius;
H.pruneEmpty(doc, "moduleOverrides.top.right.settings.cornerRadius".split("."));
eq(doc, { moduleOverrides: { keep: { radius: 4 } } });
const guarded = { a: { b: 1, c: {} } };
H.pruneEmpty(guarded, "a.c.x".split("."));
eq(guarded, { a: { b: 1 } });

// the stored unused list is dropped on load (nothing reads it); null bays and non-array sections are tolerated
const layout = {
    bars: {
        top: {
            left: ["clock"],
            center: null,
            right: ["settings", "volume"],
            notches: [null, { modules: ["expander"] }],
            unused: ["settings", "herdr", "expander", "volume"]
        }
    }
};
eq(H.normalizeLayout(layout), true);
eq("unused" in layout.bars.top, false);
eq(layout.bars.top.right, ["settings", "volume"]);

// retired media is stripped from sections, bays and overrides
const mediaLayout = {
    bars: { top: { left: ["media", "barcode", "clock"], right: ["media", "barcode"], notches: [{ modules: ["media", "barcode", "expander"] }] } },
    moduleOverrides: { "top.left.media": { a: 1 }, "top.left.barcode": { a: 2 }, "top.right.clock": { modules: ["media", "barcode"] } }
};
eq(H.normalizeLayout(mediaLayout), true);
eq(mediaLayout.bars.top.left, ["clock"]);
eq(mediaLayout.bars.top.right, []);
eq(mediaLayout.bars.top.notches[0].modules, ["expander"]);
eq(mediaLayout.moduleOverrides, { "top.right.clock": { modules: [] } });

// retired telemetry modules (CPU/MEM meters, CPU/MEM chip, SYS.STATUS) vanish from saved layouts and presets
const telem = {
    bars: { bottom: { left: ["cpumeter", "memmeter"], center: ["sysstatus"], right: ["notifications"], unused: ["cpumem", "net"],
                      notches: [{ modules: ["cpumem", "clock"] }] } },
    moduleOverrides: { "bottom.left.cpumeter": { split: true }, "bottom.right.notifications": { modules: ["sysstatus"] } }
};
eq(H.normalizeLayout(telem), true);
eq(telem.bars.bottom.left, []);
eq(telem.bars.bottom.center, []);
eq("unused" in telem.bars.bottom, false);
eq(telem.bars.bottom.notches[0].modules, ["clock"]);
eq(telem.moduleOverrides, { "bottom.right.notifications": { modules: [] } });

// retired layout key: weather (RadialHub tile removed)
const weatherLayout = { bars: {}, weather: { city: "X", lat: 1, lon: 2 } };
eq(H.normalizeLayout(weatherLayout), true);
eq("weather" in weatherLayout, false);
const currentWeather = { bars: {}, weather: { place: "Tarragona", units: "metric" } };
eq(H.normalizeLayout(currentWeather), false);
eq(currentWeather.weather.place, "Tarragona");
eq(H.normalizeLayout({ bars: {} }), false);

// retired geometry key
const geometry = { global: { cornerRadius: 8 }, cornerArc: { enabled: true } };
eq(H.stripRetiredGeometry(geometry), true);
eq("cornerArc" in geometry, false);
const dots = { dotVisualizer: { top: { dotEnabled: true, dotMode: "combined" }, bottom: { dotEnabled: false } } };
eq(H.stripRetiredGeometry(dots), true);
eq(dots.dotVisualizer, { top: { dotEnabled: true }, bottom: { dotEnabled: false } });
eq(H.stripRetiredGeometry({ global: {} }), false);
eq(H.stripRetiredGeometry(null), false);

// malformed inputs never throw
eq(H.normalizeLayout(null), false);
eq(H.normalizeLayout({ bars: { top: { left: "nope" } } }), false);
eq(H.normalizeLayout({ bars: { top: { unused: "nope" } } }), true);   // any stored unused goes, whatever its shape
eq(H.stripRetiredMedia({}), false);

// IPC hardening boundaries added with the security audit fixes
const V = runInNewContext(validatorSource() + "\nthis");
const P = runInNewContext(readFileSync(new URL("../services/state/IpcParse.js", import.meta.url), "utf8").replace(/^\.pragma library\s*/m, "") + "\nthis");
const themeSource = readFileSync(new URL("../services/Theme.qml", import.meta.url), "utf8");
const presetBody = /readonly property var motionPresets:\s*\(\{([\s\S]*?)\n\s*\}\)/.exec(themeSource)?.[1];
assert.ok(presetBody, "Theme.motionPresets must be parseable");
const presetKeys = [...presetBody.matchAll(/^ {8}([A-Za-z][A-Za-z0-9_]*)\s*:/gm)].map((match) => match[1]);
eq(V.motions, presetKeys);
for (const motion of ["m3", "snappy", "fluid", "bouncy", "smooth", "fade", "pop", "zoom"])
    eq(V.checkValue("theme", "motion", motion), "");
for (const motion of ["nonsense", 42, null, "M3"])
    eq(V.checkValue("theme", "motion", motion), `ERR: theme.motion must be one of m3|snappy|fluid|bouncy|smooth|fade|pop|zoom, got ${JSON.stringify(motion)}`);
eq(V.checkValue("theme", "motion", undefined), "");
eq(V.isPresetId("minimal-islands"), true);
eq(V.isPresetId("hud-max_2"), true);
for (const bad of ["", "../etc/passwd", "a/b", ".hidden", "__proto__", "a b", "a.json"])
    eq(V.isPresetId(bad), false);
eq(P.parseHyprOption("general:gaps_in", "4"), { value: 4 });
eq(P.parseHyprOption("general:gaps_in", "4 4 4 4"), { value: "4 4 4 4" });
eq(P.parseHyprOption("general:gaps_in", "4; exec rm"), { error: "ERR: invalid Hyprland option value" });
eq(P.parseHyprOption("misc:vrr", "3"), { error: "ERR: invalid Hyprland option value" });
eq(P.parseHyprOption("misc:vrr", "1"), { value: 1 });
eq(P.parseHyprOption("decoration:blur:enabled", "true"), { value: true });
eq(P.parseHyprOption("decoration:blur:enabled", "yes"), { error: "ERR: invalid Hyprland option value" });
eq(P.parseHyprOption("general:col:active_border", "rgb(ff0000)"), { error: "ERR: unsupported Hyprland option" });

// chameleon-mdm: IPC type checks keep boolean / numeric defaults typed; strings, objects and unknown keys pass
const defs = { reducedMotion: false, bars: { top: { height: 32, shape: "islands" } }, tokens: {} };
eq(V.checkIpcType(defs, "reducedMotion", true), "");
eq(V.checkIpcType(defs, "reducedMotion", "yes"), 'ERR: reducedMotion must be true or false, got "yes"');
eq(V.checkIpcType(defs, "reducedMotion", 1), "ERR: reducedMotion must be true or false, got 1");
eq(V.checkIpcType(defs, "bars.top.height", 40), "");
eq(V.checkIpcType(defs, "bars.top.height", "40"), 'ERR: bars.top.height must be a finite number, got "40"');
eq(V.checkIpcType(defs, "bars.top.shape", "pill"), "");
eq(V.checkIpcType(defs, "bars.top.shape", 3), "");            // string defaults are not narrowed
eq(V.checkIpcType(defs, "tokens.textPrimary", "#FFF"), "");   // no default → passes
eq(V.checkIpcType(defs, "reducedMotion", undefined), "");     // unset
eq(V.lookup(defs, "bars.top.height"), 32);
assert.equal(V.lookup(defs, "bars.nope.height"), undefined); checks++;
eq(P.parseDnd("on"), { value: true });
eq(P.parseDnd("0"), { value: false });
eq(P.parseDnd("toggle"), { value: "toggle" });
eq(P.parseDnd("maybe"), { error: 'ERR: dnd expects on|off|toggle, got "maybe"' });
const bentoSource = readFileSync(new URL("../modules/bento/BentoLogic.js", import.meta.url), "utf8");
const BL = runInNewContext(bentoSource.replace(/^\.pragma library\s*/m, "") + "\nthis");
eq(BL.isView(""), true);
eq(BL.isView("wifi"), true);
eq(BL.isView("bogus"), false);

// pinned apps survive a preset switch: placement + saved app override are carried into the new layout
const pinnedBefore = { bars: { top: { left: ["workspaces", "pinned", "herdr"] } }, moduleOverrides: { "top.left.pinned": { apps: ["kitty", "zen"] } } };
const pinnedPlace = H.findPinned(pinnedBefore);
eq(pinnedPlace, { barId: "top", section: "left", index: 1 });
const pinnedNext = { bars: { top: { left: ["workspaces"] } }, moduleOverrides: {} };
H.carryPinned(pinnedNext, pinnedPlace, { apps: ["kitty", "zen"] });
eq(pinnedNext.bars.top.left, ["workspaces", "pinned"]);
eq(pinnedNext.moduleOverrides["top.left.pinned"], { apps: ["kitty", "zen"] });
eq(H.findPinned({ bars: { top: { left: ["clock"] } } }), null);
const noPin = { bars: { top: { left: ["clock"] } } };
H.carryPinned(noPin, null, null);
eq(noPin.bars.top.left, ["clock"]);
const railPlace = H.findPinned({ bars: { left: { bottom: ["pinned", "settings"] } } });
eq(railPlace, { barId: "left", section: "bottom", index: 0 });
const railNext = { bars: { left: { center: ["workspaces"] } } };
H.carryPinned(railNext, railPlace, null);
eq(railNext.bars.left.bottom, ["pinned"]);
const bayPlace = H.findPinned({ bars: { top: { notches: [{ modules: ["pinned"] }] } } });
eq(bayPlace, { barId: "top", bay: 0 });
// a look with a place of its own for them keeps it, once, and gets the person's apps; a hidden bar is no place
const ownPlace = { bars: { top: { enabled: false, left: ["pinned"] }, bottom: { mode: "notched", left: ["launcher", "pinned"] } }, moduleOverrides: {} };
H.carryPinned(ownPlace, pinnedPlace, { apps: ["kitty"] });
eq(ownPlace.bars.bottom.left, ["launcher", "pinned"]);
eq(ownPlace.bars.top.left, ["pinned"]);
eq(ownPlace.moduleOverrides, { "bottom.left.pinned": { apps: ["kitty"] } });
eq(H.pinnedKey(H.findPinned({ bars: {}, corners: { bl: ["pinned"] } })), "corner.bl.pinned");

// audit wave 1: Hypr's overlay ring honours the border saved by `hypr general:col:active_border …` (persisted with ':')
eq(/extra\["general:col:active_border"\] === undefined/.test(readFileSync(new URL("../services/Hypr.qml", import.meta.url), "utf8")), true);
// audit wave 1 (CHAM-AUDIT-W1-STATE): prototype-named keys are not settings and never throw
for (const k of ["toString", "valueOf", "hasOwnProperty"]) {
    eq(V.checkValue("layout", "moduleOverrides.x." + k, "anything"), "");
    eq(V.checkValue("layout", "bars.top." + k, 3), "");
}
for (const k of ["constructor", "__proto__", "prototype"]) {
    eq(V.checkValue("layout", "moduleOverrides.x." + k, "anything").startsWith("ERR"), true);
    eq(V.checkValue("layout", "bars.top." + k, 3).startsWith("ERR"), true);
}
eq(V.checkValue("layout", "barStyle", "toString").startsWith("ERR"), true);
// IPC writes keep container shapes (lists stay lists, objects stay objects)
const ipcDefs = { bars: { top: { notches: [], left: ["clock"] } }, inkwell: { enabled: false } };
eq(V.checkIpcType(ipcDefs, "bars.top.notches", "oops").startsWith("ERR"), true);
eq(V.checkIpcType(ipcDefs, "bars.top.notches", [{ pos: 0.5 }]), "");
eq(V.checkIpcType(ipcDefs, "inkwell", [1]).startsWith("ERR"), true);
eq(V.checkIpcType(ipcDefs, "inkwell", "on").startsWith("ERR"), true);
eq(V.checkIpcType(ipcDefs, "inkwell", { enabled: true }), "");
eq(V.checkIpcType(ipcDefs, "bars.top", null), "");
// expander / notch toggles moved into StateHelpers keep their behaviour
const TL = { bars: { top: { left: ["clock"], right: ["volume", "net"], notches: [{ modules: ["volume"] }], notchMotion: { modules: ["volume"] } } }, moduleOverrides: {} };
H.toggleExpanderChild(TL, "top", "top.right.expander", "volume", true);
eq(TL.moduleOverrides["top.right.expander"].modules, ["volume"]);
eq([TL.bars.top.right, TL.bars.top.notches[0].modules, TL.bars.top.notchMotion.modules], [["net"], [], []]);
H.toggleExpanderChild(TL, "top", "top.right.expander", "volume", true);
eq(TL.moduleOverrides["top.right.expander"].modules, []);
eq(H.toggleNotchChild(TL, "nope", "clock", true), false);
eq(H.toggleNotchChild(TL, "top", "clock", true), true);
eq([TL.bars.top.notchMotion.modules, TL.bars.top.left], [["clock"], []]);
H.toggleNotchChild(TL, "top", "clock", false);
eq(TL.bars.top.notchMotion.modules, []);

// chameleon-66b: bars.<id>.prism writes are checked key by key
eq(V.checkValue("layout", "bars.top.prism", { enabled: true, faces: [{ name: "SYS", keys: ["net", "volume"] }], home: 0, feel: "snappy", homeDelay: 6, tilt: 6, react: true, layout: "wings" }), "");
eq(V.checkValue("layout", "bars.top.prism.prevShape", undefined), "");
// wings: { faces, home } per side, same rules as the centre
eq(V.checkValue("layout", "bars.top.prism.wings", { left: { faces: [{ name: "GO", keys: ["launcher"] }], home: 0 }, right: { faces: [], home: 0 } }), "");
eq(V.checkValue("layout", "bars.top.prism.wings.left.home", 2), "");
eq(V.checkValue("layout", "bars.top.prism.wings.middle", {}).startsWith("ERR"), true);
eq(V.checkValue("layout", "bars.top.prism.wings.left.colour", "red").startsWith("ERR"), true);
eq(V.checkValue("layout", "bars.top.prism.wings.right.faces", [{ name: "X", keys: ["bad key!"] }]).startsWith("ERR"), true);
eq(V.checkValue("layout", "bars.top.prism.wings.left.faces", [null]).startsWith("ERR"), true);
eq(V.checkValue("layout", "bars.top.prism.wings.left.home", 9).startsWith("ERR"), true);
for (const [p, v] of [["enabled", "yes"], ["feel", "bouncy"], ["layout", "left"], ["home", 1.5], ["home", 9], ["homeDelay", -1], ["tilt", 40],
                      ["prevShape", "blob"], ["faces", "SYS"], ["faces", Array(7).fill({ name: "X", keys: [] })],
                      ["faces", [null]], ["faces", [{ name: "WAY TOO LONG NAME", keys: [] }]], ["faces", [{ name: "A", keys: "clock" }]],
                      ["faces", [{ name: "A", keys: ["clock; rm"] }]], ["", []]])
    eq(V.checkValue("layout", "bars.top.prism" + (p ? "." + p : ""), v).startsWith("ERR"), true);

console.log(`StateHelpers: ${checks} assertions passed`);
