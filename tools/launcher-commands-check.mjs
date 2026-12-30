#!/usr/bin/env node
// launcher-commands-check — pure checks for the local launcher command parser.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";

const source = readFileSync(new URL("../modules/launcher/LauncherCommands.js", import.meta.url), "utf8");
const C = runInNewContext(source.replace(/^\.pragma library\s*/m, "") + "\nthis");
let checks = 0;
const eq = (actual, expected) => { assert.deepEqual(JSON.parse(JSON.stringify(actual)), expected); checks++; };

eq(C.evaluate("2+2*3"), 8);
eq(C.evaluate("(1+2)/2"), 1.5);
eq(C.evaluate("10%3"), 1);
eq(C.evaluate("-(2+3)"), -5);
eq(C.evaluate("1/0"), null);
eq(C.evaluate("2+"), null);
eq(C.evaluate("2+" + "*3"), null);

eq(C.convert("# 10 cm in in"), { value: "3.937008", unit: "in" });
eq(C.convert("# 1 kg in lb"), { value: "2.204623", unit: "lb" });
eq(C.convert("# 100 c in f"), { value: "212", unit: "f" });
eq(C.convert("# 32 f in c"), { value: "0", unit: "c" });
eq(C.convert("# 273.15 k in c"), { value: "0", unit: "c" });
eq(C.convert("# 10 cm in kg"), null);
eq(C.convert("# nope"), null);

const emojis = [
    { emoji: "👋", name: "waving hand", keywords: ["wave", "hello"], category: "people" },
    { emoji: "🌊", name: "water wave", keywords: ["sea", "ocean"], category: "nature" },
    { emoji: "🫡", name: "saluting face", keywords: ["salute", "yes"], category: "people" }
];
const wave = C.emojiRows(": wave", emojis);
eq(wave.length, 2);
eq(wave[0].name, "🌊");
eq(wave.some(r => r.name === "👋"), true);
eq(wave[0].kind, "EMOJI");
eq(C.emojiRows(":", emojis).length, 0);
eq(C.emojiRows(": saluting", emojis)[0].name, "🫡");

const calc = C.rows("= 2+2*3", emojis);
eq(calc.length, 1);
eq(calc[0].kind, "CALC");
eq(calc[0].name, "8");
eq(calc[0].value, "8");
eq(calc[0].smart, true);
eq(calc[0].command, true);
eq(C.rows("= nope", emojis)[0].kind, "WARN");
eq(C.rows("# 10 cm in in", emojis)[0].name, "3.937008 in");
eq(C.rows(": wave", emojis)[0].kind, "EMOJI");
eq(C.rows(": nope", emojis)[0].kind, "INFO");
eq(C.rows("kitty", emojis).length, 0);

// Extended calc (^, sqrt, pi, auto-calc)
eq(C.evaluate("2^3^2"), 512);
eq(C.evaluate("sqrt(144)+round(pi)"), 15);
eq(C.isAutoCalc("2+2*3"), true);
eq(C.isAutoCalc("sqrt(81)"), true);
eq(C.isAutoCalc("firefox"), false);
// a unit conversion works without the # too; words that only look like one do not
eq(C.rows("12 km to mi", [])[0].name, "7.456454 mi");
eq(C.rows("12 km to mi", [])[0].autoCalc, true);
eq(C.activeMode("12 km to mi", false), "units");
eq(C.rows("2 days to go", []).length, 0);
eq(C.rows("1 password in browser", []).length, 0);
eq(C.rows("2+2*3", emojis)[0].name, "8");
eq(C.rows("2+2*3", emojis)[0].autoCalc, true);

// Extended units (data, volume, speed, time)
eq(C.convert("# 2 gb in mb"), { value: "2048", unit: "mb" });
eq(C.convert("# 1 h in min"), { value: "60", unit: "min" });
eq(C.convert("# 36 kmh in mps"), { value: "10", unit: "mps" });
eq(C.convert("# 1000 ml in l"), { value: "1", unit: "l" });

// File & Translate query parsers + activeMode
eq(C.parseFileQuery("~/Documents"), { mode: "browse", path: "~/Documents" });
eq(C.parseFileQuery("file: report"), { mode: "find", term: "report" });
eq(C.parseFileQuery("firefox"), null);
eq(C.parseTranslateQuery("tr es hello world"), { from: "auto", to: "es", text: "hello world" });
eq(C.parseTranslateQuery("tr es:en hola"), { from: "es", to: "en", text: "hola" });
eq(C.parseTranslateQuery("terminal"), null);
eq(C.activeMode("~/Documents", false), "files");
eq(C.activeMode("tr es hi", false), "trans");
eq(C.activeMode("2+2", false), "calc");
eq(C.activeMode("# 1 gb in mb", false), "units");
eq(C.activeMode(": wave", false), "emoji");
eq(C.activeMode("firefox", true), "clip");

console.log(`launcher-commands-check: ${checks} assertions passed`);
